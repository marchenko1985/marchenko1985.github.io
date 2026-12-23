# Generate GraphQL filters from the fields of a Firestore document

I found two versions of a city search in an experiment called `elasticql`. The first defined a GraphQL input type by hand. The next asked which filters could be derived from the existing `City` type. The resolver queried Firestore. A separate Elasticsearch script only ran `match_all`.

## Start with a query that needs two bounds

```graphql
{
  cities(input: {
    capital: false
    population: [{ gt: 0 }, { lt: 1000000 }]
  }) {
    id
    country
    population
  }
}
```

The list lets the client supply several conditions for one field. They are combined with AND. A single object containing both bounds also works.

## Derive the input once at startup

The city type had an ID, a string country, a Boolean capital flag and an integer population. The demo only generated filters for the last two. Here is a reduced version using GraphQL.js constructors.

```js
const fields = {};
for (const [name, field] of Object.entries(cityType.getFields())) {
  if (field.type === GraphQLBoolean) {
    fields[name] = { type: GraphQLBoolean };
  }
  if (field.type === GraphQLInt) {
    const comparison = new GraphQLInputObjectType({
      name: "City" + name + "Comparison",
      fields: {
        eq: { type: GraphQLInt },
        lt: { type: GraphQLInt },
        gt: { type: GraphQLInt }
      }
    });
    fields[name] = { type: new GraphQLList(comparison) };
  }
}
const cityInput = new GraphQLInputObjectType({ name: "CityInput", fields });
```

The root field was `cities(input: CityInput!): [City]!`. The server printed the generated schema with `printSchema(schema)` and passed the SDL and resolvers to Apollo's `buildFederatedSchema`. Printing it also gives a quick check for missing filters. For instance, wrapping `GraphQLInt` in `GraphQLNonNull` breaks the identity comparison above.

## Keep false and zero

The old resolver checked whether the Boolean was defined, but tested each numeric bound with `if (gt)`. That silently dropped the lower bound in the opening query. Here is the corrected translation, treating null as omitted.

```js
function cityQuery(collection, input) {
  let q = collection.limit(100);
  if (input.capital != null) q = q.where("capital", "==", input.capital);
  for (const bounds of input.population ?? []) {
    for (const [key, op] of Object.entries({ eq: "==", lt: "<", gt: ">" })) {
      if (bounds?.[key] != null) q = q.where("population", op, bounds[key]);
    }
  }
  return q;
}

async function cities(_, { input }) {
  const snapshot = await cityQuery(firestore.collection("cities"), input).get();
  return snapshot.docs.map(doc => ({ ...doc.data(), id: doc.id }));
}
```

For a regression test, seed three non-capitals with populations 0, 1 and 1000000 and one capital with population 1. Only the non-capital with population 1 should survive. Try the query against the intended Firestore project as well. A compound query may require an index.

The generator and resolver can drift apart. Adding an integer field to the output would advertise another filter that this resolver ignores. Before expanding it, I'd define one list of allowed fields and operators and use it for both schema generation and translation.
