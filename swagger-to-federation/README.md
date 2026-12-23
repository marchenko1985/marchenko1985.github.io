# Putting an existing Swagger API behind Apollo Federation

Could we try GraphQL without asking the team maintaining a REST API to rewrite it? In 2019 I tried using the Swagger document as the starting point. The experiment had two Node processes. One generated a GraphQL service from the document. The other was an Apollo gateway with just that service registered.

## Generate the schema and pick an entity

These are the APIs from the original experiment, with a local example URL. The package versions matter if you try this again. Modern Apollo gateways use different configuration.

```js
const { ApolloServer } = require("apollo-server");
const { createSchema } = require("swagger-to-graphql");
const { transformSchemaFederation } = require("graphql-transform-federation");

async function start(callBackend) {
  const schema = await createSchema({
    swaggerSchema: "http://localhost:8080/swagger/docs/v1",
    callBackend
  });

  const federated = transformSchemaFederation(schema, {
    CityDataLocalized: { keyFields: ["id"] }
  });
  await new ApolloServer({ schema: federated }).listen({ port: 4001 });
}
```

The converter provided the operations. I still had to inspect the generated type names and decide what identified a city. The equivalent declaration in SDL would be `@key(fields: "id")` on `CityDataLocalized`. If names depend on language, two requests for the same ID may need different language headers.

## Where the HTTP request actually happens

The converter passed a request description to our callback. Here is a reduced reconstruction for JSON and form bodies, using a trusted base URL and headers supplied by the adapter.

```js
async function callBackend({ requestOptions: options }) {
  const { method, baseUrl, path, query, headers, body, bodyType } = options;
  const url = new URL(baseUrl + path);
  if (query) url.search = new URLSearchParams(query).toString();

  const init = { method, headers: { ...headers } };
  if (body != null) {
    if (bodyType === "json") {
      init.headers["Content-Type"] = "application/json";
      init.body = JSON.stringify(body);
    } else {
      init.body = new URLSearchParams(body);
    }
  }

  const response = await fetch(url, init);
  if (!response.ok) throw new Error("Upstream HTTP " + response.status);
  const text = await response.text();
  if (!text) return null;
  try { return JSON.parse(text); }
  catch { return text; }
}

start(callBackend).catch(console.error);
```

The original used `node-fetch`. It tried to parse JSON and fell back to text because some operations returned plain strings. I would test the callback directly with a fake upstream before debugging the gateway. For example, a query value of `A&B` should arrive as one value, and a JSON body containing `false` should survive serialization. The original truthiness check dropped that body.

## Put the gateway in front

In the second process the interesting part was just the service list.

```js
const { ApolloGateway } = require("@apollo/gateway");
const { ApolloServer } = require("apollo-server");

async function main() {
  const gateway = new ApolloGateway({
    serviceList: [{ name: "swagger", url: "http://localhost:4001/graphql" }]
  });
  const { schema, executor } = await gateway.load();
  await new ApolloServer({ schema, executor }).listen({ port: 4000 });
}

main().catch(console.error);
```

First query `{ _service { sdl } }` directly on port 4001 and inspect the city key. Then take one generated root query and run it on both ports. That separates schema generation and REST translation from gateway composition.

The demo stopped at one service. To prove a cross-service join, add another service that returns a city reference with its type and ID, then request the localized name through the gateway. Check that the city service can resolve that reference by ID. Declaring a key alone doesn't tell it which REST operation to call.
