# Getting GraphQL validation and JSON variables working together in Monaco

The interesting part of putting a VS Code-style query editor in a web page was making the second editor understand the first one. If the operation declares `$name: String!`, typing `{"name":42}` in a separate JSON editor should produce an error without sending a request.

The original React experiments used Monaco, a GraphQL worker and a schema fetched by introspection. I reduced them to two editors and a local schema so I could test diagnostics independently of an API.

## Rebuild the small example

Save [main.js](main.js.txt) as `main.js` in an empty directory. I used Node 24 and these versions to reproduce the experiment.

```sh
npm init -y
npm pkg set type=module
npm install vite@7.0.4 monaco-editor@0.52.2 monaco-graphql@1.7.1 graphql@16.11.0
```

Create `index.html`. Both containers need a height before the editors mount.

```html
<!doctype html>
<meta charset="utf-8">
<title>GraphQL and variables</title>
<div id="operation" style="height: 45vh"></div>
<div id="variables" style="height: 35vh"></div>
<script type="module" src="/main.js"></script>
```

Add this line to `vite.config.js`.

```js
export default { worker: { format: 'es' } }
```

Then run `npx vite build` and `npx vite preview`. Open the local URL it prints. The sample only edits and validates. It never executes a query.

## Three workers and two stable names

The saved Vite project used a plugin to register workers. In this reconstruction Vite's `?worker` imports supply constructors. Pick the constructor by Monaco's language label.

```js
self.MonacoEnvironment = {
  getWorker(_, label) {
    if (label === 'graphql') return new GraphQLWorker()
    if (label === 'json') return new JsonWorker()
    return new EditorWorker()
  }
}
```

My first production build stopped at the GraphQL worker with `UMD and IIFE output formats are not supported for code-splitting builds`. Setting the **worker** format to ES modules fixed it. Changing the main bundle's output format wouldn't address the failing worker build.

An editor is a view. The model holds the text and has a URI. The URI is how the GraphQL integration finds the JSON document to validate. I use the same two URI objects when creating the models and when configuring diagnostics.

```js
const query = Uri.parse('file:///operation.graphql')
const vars = Uri.parse('file:///variables.json')

initializeMode({
  schemas: [{
    uri: 'file:///schema.graphql',
    introspectionJSON: introspectionFromSchema(schema)
  }],
  diagnosticSettings: {
    validateVariablesJSON: { [query.toString()]: [vars.toString()] },
    jsonDiagnosticSettings: { validate: true, schemaValidation: 'error' }
  }
})
```

The local schema is `type Query { greeting(name: String!): String! }`. For a remote endpoint the original version sent `getIntrospectionQuery()`. Check the response for errors and pass the object containing `__schema` from `response.data` as `introspectionJSON`. A saved introspection result also works when interactive introspection is disabled.

## Check both directions

1. Start with `query Hello($name: String!) { greeting(name: $name) }` and `{"name":"Ada"}`.
2. Change Ada to the number 42. Chromium showed `Incorrect type. Expected "string".` Restore the string and the error clears.
3. Replace `greeting` with `unknown` while keeping the variable declaration and argument. The operation editor should flag the field. Restore it.
4. Try `{ greeting(name: "Ada") }`. The operation now declares no variables. The old JSON property can itself become an error. Clear the variables to `{}`.

In React I'd initialize the language integration once, reuse models for the same document and dispose editor views on unmount. Give independent tabs different URI pairs. Otherwise typing in one tab can silently edit the model used by another.
