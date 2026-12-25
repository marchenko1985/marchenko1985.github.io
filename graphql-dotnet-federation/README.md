# Teaching our GraphQL.NET services to speak Apollo Federation

When we started using GraphQL, we already wanted separate services. That left an awkward question. If one service knows which articles a user saved and another owns the articles, who joins the two?

I wanted the frontend to send one query.

```graphql
{
  savedArticles {
    id
    title
  }
}
```

The saved-items service could return article IDs. It had no reason to keep a copy of every title. Apollo's gateway could do the join if both services agreed on what identified an article and how to look it up.

In 2020 I couldn't find a ready-made way to express that agreement in our C# graph types. This was the part I enjoyed most. I got to open up GraphQL.NET, work out how it represented a schema internally and extend the library in the same style as its own field builders.

## What the gateway needed

Here is a small reconstruction using the Federation 1 conventions of the time. The articles service owns the entity.

```graphql
type Article @key(fields: "id") {
  id: ID!
  title: String!
}
```

The saved-items service knows just enough to point at it.

```graphql
type Query {
  savedArticles: [Article!]!
}

extend type Article @key(fields: "id") {
  id: ID! @external
}
```

The gateway needs two different things from a service. At composition time it can ask for the schema text with `{ _service { sdl } }`. At request time it can send a list of references to `_entities`. Printing a perfect schema proves nothing about whether the second call works.

## Use the schema printer as a test

The NuGet version of the demo targeted .NET Core 3.1, with `GraphQL` version `3.0.0-preview-1354`. That preview already had a federation schema builder for the schema definition language (SDL) and a printer. This gave me a reference implementation for the C# API I wanted.

The original printer experiment used a local User and an Article extension. It even declared the title as external to check that a C# property called Name printed as title. This was a printer test, separate from the two-service example above.

```csharp
var fromText = GraphQL.Utilities.Federation.FederatedSchema.For(@"
    type Query { article: Article }
    type User @key(fields: ""id"") { id: ID! }
    extend type Article @key(fields: ""id"") {
        id: ID! @external
        title: String! @external
    }
");

var fromCode = new Schema();
var expected = new FederatedSchemaPrinter(fromText).PrintFederatedSchema();
var actual = new FederatedSchemaPrinter(fromCode).PrintFederatedSchema();
Console.WriteLine(Cleanup(expected) == Cleanup(actual));
```

The old `Cleanup` removed scalar declaration lines and collapsed repeated newlines. It made a quick comparison easier but also hid missing scalars. Today I'd compare the parsed definitions and test the scalars separately. The archive contains the comparison code without its console output.

## Where did the directives go?

I could construct a field called `id` with the right type and still lose the fact that it belonged to another service. The first prototype attached syntax tree nodes directly to metadata. The next one hid that behind a base class and extension methods.

```csharp
public class UserType : FederatedObjectGraphType<User>
{
    public UserType()
    {
        Key("id");
        Field(x => x.Id, type: typeof(NonNullGraphType<IdGraphType>));
    }
}

public class ArticleType : FederatedObjectGraphType<Article>
{
    public ArticleType()
    {
        ExtendByKey("id");
        Field(x => x.Id, type: typeof(NonNullGraphType<IdGraphType>))
            .External();
        Field(x => x.Name).Name("title").External();
    }
}
```

The useful debugging trick was to build the text version first and inspect `fromText.FindType("Article").Metadata`. What did the parser leave there that my manually constructed type lacked?

The prototype used `__AST_MetaField__` for the definition and `__EXTENSION_AST_MetaField__` for a list of extension nodes. Those strings were internal conventions of that preview. The following methods are shortened from the experiment.

```csharp
public void Key(string fields) => this.BuildAstMeta("key", fields);

public void ExtendByKey(string fields)
{
    this.BuildExtensionAstMeta("key", fields);
    this.BuildAstMeta("key", fields);
}
```

The helper built a directive node with a name and, for a key, a string argument called `fields`. It appended that node to the definition's directives and stored the definition on the metadata provider. For `External()` the provider was the builder's `FieldType` and the directive had no arguments. Returning the same builder let me keep chaining calls. The same mechanism supported [requires and provides](/apollo-provides/).

One detail I'd change is that the extension helper replaced the list with a new one each time. A second key could wipe out the first extension entry. A two-key type is a better regression test than another single-key type.

## Follow one reference through the gateway

For the opening query the gateway can first ask the saved-items service for `__typename` and `id`. With those values it can send the following operation to the articles service.

```graphql
query Titles($refs: [_Any!]!) {
  _entities(representations: $refs) {
    ... on Article { id title }
  }
}
```

```json
{
  "refs": [
    { "__typename": "Article", "id": "7" },
    { "__typename": "Article", "id": "404" },
    { "__typename": "Article", "id": "7" }
  ]
}
```

My C# extension stored a reference resolver on the type under `__FedResolver__`. The query field looked up that type for each representation. Here is the core of the loop, omitting the surrounding field registration.

```csharp
var results = new List<object>();
foreach (var reference in representations)
{
    var name = reference["__typename"].ToString();
    var type = context.Schema.FindType(name);
    var resolver = type?.GetMetadata<IFederatedResolver>("__FedResolver__");
    if (resolver == null)
    {
        results.Add(reference);
        continue;
    }
    results.Add(await resolver.Resolve(new FederatedResolveContext {
        Arguments = reference,
        ParentFieldContext = (ResolveFieldContext)context
    }).ConfigureAwait(false));
}
return results;
```

That fallback passed the reference through. A service that only contributes fields might already have everything it needs in the reference. An unknown type or a missing owner lookup deserves explicit handling. Passing the reference through cannot fetch a title.

The saved code had a TODO for DataLoader. Awaiting each lookup inside the loop can turn one gateway request into a series of database round trips. Fetch the distinct IDs once, then reconstruct the output in request order. Here is a small executable test for the part that's easy to get wrong.

```js
const assert = require("node:assert/strict");

async function resolveArticles(refs, fetchByIds) {
  const ids = [...new Set(refs.map(ref => ref.id))];
  const rows = await fetchByIds(ids);
  const byId = new Map(rows.map(row => [row.id, row]));
  return refs.map(ref => byId.get(ref.id) ?? null);
}

const article = { __typename: "Article", id: "7", title: "First steps" };
const refs = ["7", "404", "7"].map(id => ({ __typename: "Article", id }));
resolveArticles(refs, async ids => {
  assert.deepEqual(ids, ["7", "404"]);
  return [article];
}).then(rows => assert.deepEqual(rows, [article, null, article]));
```

The null belongs in the middle of the `_entities` response. Dropping it assigns the last result to the wrong position. This test stops at the entity lookup. A missing article can still cause a non-null error in the original client query.

## The companion TypeScript experiment

I also tried working on the parsed GraphQL document directly. The `ensureFederated` visitor collected names of types carrying `@key`, including extensions, and added missing definitions such as `_Any`, `_FieldSet`, `_Service` and the `_Entity` union. It skipped creating the union when there were no keyed types. The tests also checked descriptions of generated definitions.

Here is a reduced version of the discovery step using the JavaScript `graphql` package. Collect the names before adding the union so a type and its extension can't contribute the same name twice.

```js
const { parse, visit } = require("graphql");

function entityNames(sdl) {
  const names = new Set();
  function collect(node) {
    if (node.directives?.some(d => d.name.value === "key")) {
      names.add(node.name.value);
    }
  }
  visit(parse(sdl), {
    ObjectTypeDefinition: collect,
    ObjectTypeExtension: collect
  });
  return [...names];
}
```

I would run the transformation twice and check that the second pass adds nothing. Then test the running service separately. The C# console program queried `_service` on the text-built schema. Its code-built example used an ordinary Query class, and the sample union only listed Article. I didn't find an end-to-end run showing the gateway resolving both services.

That's the distinction I'd keep if I built this again. The printer tells me whether another service can discover the key. A request containing a duplicate and a missing ID tells me whether it can actually use it.

## Where should the federation logic live?

Before we settled on federation, we tried several ways to introduce GraphQL across our services. Our October 2020 experiments left me with a useful test for each option. Suppose Accounts already exposes `account(id: ID!)`. What has to change for a gateway to send it an Account reference?

### Inside GraphQL.NET

A separate C# prototype looked up the graph type by the representation's `__typename`, then read an `IFederatedResolver` stored in the type's metadata under `__FedResolver__`. It passed the whole representation to that resolver. It collected one task per input and used `Task.WhenAll` so the results stayed in input order even when the lookups finished out of order.

That code returned the representation itself when it couldn't find the type or resolver. There is a useful case for that fallback. In another demo, two services independently extended `Company`. One contributed badges and the other contributed two group membership flags. A field resolver that only needs a company ID can work with the reference alone. Returning the ID won't magically populate a missing company name, though. I'd test unknown types separately and reject them explicitly.

### Outside the service

We also tried leaving Accounts alone. A Node process introspected its GraphQL endpoint, built an executable schema that forwarded operations to it and added federation support to that schema. Here's the core of the Accounts wrapper using the APIs of the time. The variable `link` points to the original Accounts endpoint.

```js
const remote = makeRemoteExecutableSchema({
  schema: await introspectSchema(link),
  link
});

const schema = transformSchemaFederation(remote, {
  Query: { extend: true },
  Account: {
    keyFields: ["id"],
    resolveReference: ({ id }, context, info) => delegateToSchema({
      schema: info.schema,
      operation: "query",
      fieldName: "account",
      args: { id },
      context,
      info
    })
  }
});
```

The gateway talks to the wrapper. The wrapper translates an entity lookup back into an ordinary query against Accounts. To check the boundary, log the operations at both endpoints. For a reference to Account 42 requesting a username, expect an `_entities` request at the wrapper and a query for `account(id: "42") { username }` at the original service, allowing for aliases and extra fields.

### In GraphQL Mesh configuration

The Mesh experiment put the same schema declarations in YAML. This fragment came from the transforms on the Accounts source.

```yaml
transforms:
  - federation:
      types:
        - name: Query
          config:
            extend: true
        - name: Account
          config:
            keyFields:
              - id
```

Compare the two snippets line by line. The YAML tells Mesh which field identifies an Account. Where does it say to call `account(id: ...)`? I couldn't find that mapping in the saved configuration or a trace proving the join worked. That's where I'd resume the experiment. Run the same reference through both adapters and inspect the upstream request before deciding how much code the configuration saves.
