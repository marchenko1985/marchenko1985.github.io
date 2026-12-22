# Sending a small image through GraphQL as a data URL

I had a mutation that accepted a file in a subgraph. Putting Apollo Gateway in front introduced a second HTTP request. Getting a file into the gateway was only half the problem. How would the subgraph get its bytes?

## Where multipart stopped

The standalone server used graphql-upload middleware and an Upload scalar. The resolver awaited the file, called createReadStream and piped it to disk. A browser could send a multipart request with operations, a map from file parts to variable paths and the file itself.

In the gateway experiment I tried a custom RemoteGraphQLDataSource. It walked the operation's variable definitions, unwrapped list and non-null types and looked for Upload. That tells me something about the query. It doesn't turn the stream into a new multipart request. The saved branch for Upload still calls the same super.process as the ordinary branch. It would also miss an Upload nested inside an input object.

I wouldn't use that code as evidence that multipart forwarding worked. The sibling experiment changed the representation so the entire request could travel as JSON.

## What the browser sends

FileReader.readAsDataURL returns a string with a media type and the encoded content. For small images the original mutation accepted that string and echoed it so the client could display the result.

```javascript
function readImage(file) {
  return new Promise((resolve, reject) => {
    if (file.size > 256 * 1024) return reject(new Error("Image too large"))
    const reader = new FileReader()
    reader.onload = () => resolve(reader.result)
    reader.onerror = () => reject(reader.error)
    reader.onabort = () => reject(new Error("Read cancelled"))
    reader.readAsDataURL(file)
  })
}

async function upload(file) {
  const response = await fetch("/graphql", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      query: "mutation Demo($data: DataUrl!) { upload(data: $data) }",
      variables: { data: await readImage(file) }
    })
  })
  if (!response.ok) throw new Error("HTTP " + response.status)
  const result = await response.json()
  if (result.errors?.length) throw new Error(result.errors[0].message)
  return result.data.upload
}
```

Pass a File from an input element. An object URL starting with blob: would only give the server a browser-local reference. A data URL includes the bytes and needs no shared filesystem.

## Keep the three scalar paths consistent

The saved scalar repeated its checks in three places. The inline literal branch validated the string and then fell off the end without returning it. The browser used variables, so that path was easy to miss. Here's a reduced Node example using graphql and @graphql-tools/schema. I added a size limit and a canonical base64 check.

```javascript
import { GraphQLScalarType, Kind, graphql } from "graphql"
import { makeExecutableSchema } from "@graphql-tools/schema"

const limit = 256 * 1024
function check(value) {
  if (typeof value !== "string" || value.length > 32 + 4 * Math.ceil(limit / 3))
    throw new TypeError("Expected a small data URL")
  const match = /^data:image\/(png|jpeg|jpg);base64,([A-Za-z0-9+/]+={0,2})$/.exec(value)
  if (!match) throw new TypeError("Expected a PNG or JPEG data URL")
  const bytes = Buffer.from(match[2], "base64")
  if (bytes.length > limit || bytes.toString("base64") !== match[2])
    throw new TypeError("Oversized or malformed base64")
  return value
}

const DataUrl = new GraphQLScalarType({
  name: "DataUrl",
  serialize: check,
  parseValue: check,
  parseLiteral(node) {
    if (node.kind !== Kind.STRING) throw new TypeError("Expected a string")
    return check(node.value)
  }
})

const schema = makeExecutableSchema({
  typeDefs: `
    scalar DataUrl
    type Query { ready: Boolean! }
    type Mutation { upload(data: DataUrl!): DataUrl! }
  `,
  resolvers: {
    DataUrl,
    Query: { ready: () => true },
    Mutation: { upload: (_, { data }) => data }
  }
})
```

Try the same input as a variable and as a literal. This fixture encodes the word “hello” on purpose. The scalar checks the envelope, so both calls succeed even though the bytes aren't a PNG.

```javascript
const data = "data:image/png;base64,aGVsbG8="
const variable = await graphql({
  schema, source: "mutation($d: DataUrl!) { upload(data: $d) }",
  variableValues: { d: data }
})
const literal = await graphql({
  schema, source: 'mutation { upload(data: "' + data + '") }'
})
console.log(variable.data.upload === data, literal.data.upload === data)
```

The demo decoded the part after the comma and wrote image.png or image.jpg. For actual storage I'd decode with an image library, cap dimensions, re-encode to an allowed format and store under a generated name. Return an ID so the response doesn't repeat the upload.

Set request limits at the gateway and subgraph before parsing JSON. The scalar runs after parsing. A 256 KiB file becomes 349,528 base64 characters before the prefix, query and JSON overhead. Multiple files multiply that cost. For large files I'd upload directly to object storage and send a reference through GraphQL. The local test above covers scalar coercion, not a deployed federated route.
