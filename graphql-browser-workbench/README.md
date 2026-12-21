# Prototyping a GraphQL API entirely in the browser

I wanted to try an API design before building a service for it. A schema diagram helped with relationships, but I also wanted to see what a client would have to ask for and what the response would look like. So I put the schema, mock resolvers and three example operations on one page.

The useful shortcut was that GraphQL.js can execute a query against an in-memory schema. Even the diagram is just another query. I could change a field, press Cmd+S and see which examples broke, look at the new graph and copy the result into a design document.

## A small version of the experiment

Install `graphql` and `@graphql-tools/schema` in a browser project. This reconstruction also runs in Node as an ES module. All data is local.

```javascript
import { makeExecutableSchema } from "@graphql-tools/schema"
import { execute, getIntrospectionQuery, parse, validate, validateSchema } from "graphql"

const typeDefs = `
  type Query { book(id: ID!): Book }
  type Book { id: ID!, title: String!, author: Author! }
  type Author { name: String! }
`
const resolvers = {
  Query: {
    book: (_, { id }) => id === "1"
      ? { id, title: "Small experiments", authorId: "a" }
      : null
  },
  Book: {
    author: book => ({ name: book.authorId === "a" ? "Ada" : "Unknown" })
  }
}

async function run(schema, source) {
  try {
    const document = parse(source)
    const errors = validate(schema, document)
    if (errors.length) return { errors }
    return await execute({ schema, document })
  } catch (error) {
    return { errors: [error] }
  }
}

const schema = makeExecutableSchema({ typeDefs, resolvers })
const problems = validateSchema(schema)
if (problems.length) throw problems[0]

const queries = [
  '{ book(id: "1") { title author { name } } }',
  '{ book(id: "2") { title } }',
  '{ book(id: "1") { authorId } }'
]
const examples = []
for (const source of queries) {
  const result = await run(schema, source)
  examples.push({ source, result })
  console.log(JSON.stringify(result))
}

const graph = await run(schema, getIntrospectionQuery())
```

The first query returns a nested author. The second produces `{"data":{"book":null}}`, a valid answer for a missing book. The third fails validation because the resolver's internal object has an authorId but the public Book type doesn't expose it.

Try changing Query.book to return `Book!`. The second query still validates, yet execution now reports a non-null violation and the null propagates to the root. This is the sort of change the diagram alone didn't tell me enough about.

## Wiring the editors together

The original page used Vite, Monaco, React, GraphQL Voyager and Showdown. Each editor had its own model. The readme and generated Markdown had live previews. Request and response panes shared a height so the next pair stayed aligned.

On Ctrl+S or Cmd+S the page prevented the default browser save and did the following.

1. Build the SDL alone first so a malformed schema gets an error beside the schema editor. Then build the executable schema with the mock resolvers. Clear the previous run's results if either step fails.
2. Read each nonempty request model with `getValue()`. Parse, validate and execute against the same schema. Write formatted JSON with `setValue()` into the corresponding read-only response model. Keep errors local to the example so one broken query doesn't hide the other results.
3. Execute Voyager's own introspection document against that same instance. Pass the full execution result to the component. No HTTP endpoint or separate introspection server is required.
4. Regenerate the documentation from that run. The saved examples should reflect what the resolver actually returned.

With the Voyager API used by the prototype, the diagram step looked like this. Create the React root once and import the Voyager stylesheet in the app.

```javascript
import { createElement } from "react"
import { createRoot } from "react-dom/client"
import { Voyager, voyagerIntrospectionQuery } from "graphql-voyager"

const root = createRoot(document.getElementById("diagram"))
async function draw(schema) {
  const introspection = await run(schema, voyagerIntrospectionQuery)
  if (introspection.errors?.length) throw introspection.errors[0]
  root.render(createElement(Voyager, { introspection }))
}
```

## Keeping an example after closing the tab

The Markdown export was the feature I'd rebuild first. The original included the introduction, SDL, resolver source, each request paired with its response and a link back to the playground. This smaller version works with the example above.

```javascript
function block(language, text) {
  const runs = text.match(/`+/g) ?? []
  const fence = "`".repeat(Math.max(3, ...runs.map(s => s.length + 1)))
  return [fence + language, text, fence].join("\n")
}
const markdown = [
  "# Book lookup",
  block("graphql", typeDefs),
  ...examples.flatMap(({ source, result }) => [
    block("graphql", source),
    block("json", JSON.stringify(result, null, 2))
  ])
].join("\n\n")
```

The prototype stored the readme, schema, resolver JavaScript and three queries in URL parameters using history.pushState. It loaded the resolver editor as a JavaScript module through a temporary Blob URL, read its named `resolvers` export and revoked the URL in a finally block.

That was convenient for my own code. Revoking a URL doesn't undo code that already ran. A shared link could supply executable JavaScript, and the entire design could land in browser history or server logs. For a shared version I'd keep the resolver code fixed, load example data as JSON and export a file. Treat rendered Markdown as untrusted too. For a local prototype, exporting the actual source text from the editor preserves functions that JSON serialization would silently drop.
