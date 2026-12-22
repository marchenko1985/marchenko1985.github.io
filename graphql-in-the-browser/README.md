# Learning GraphQL in the browser, one resolver at a time

I prepared this walkthrough for a frontend lead. We had a page to build, an existing REST API and no reason to wait for a backend team to introduce GraphQL. Could we put the schema, resolvers and query execution in the page itself?

Start with a ship. Show its pilots, where they came from and the films featuring the ship. Now remove the homeworld column. How much code should we change? How many requests should disappear?

[Download the workshop and original examples](workshop.zip). Unzip it and open `workshop/index.html`. It runs offline. Edit a query, run it and watch the source reads on the right. The three presets correspond to steps 8, 15 and 16. Try the last one after working through the earlier steps.

The original 2024 files for steps 1–15 are in `original/`. They used SWAPI, external images, CDN modules and, in a few steps, TypeScript. Some examples intentionally fail. The screenshots below come from the new offline reconstruction. Its small fictional dataset makes request counts repeatable. The final exercise originally had no implementation.

## 1. Build the page with fetch

The original page started at `https://swapi.dev/api/starships/12/`. The X-wing response included its model, manufacturer and crew. The pilots and films were arrays of URLs. Each pilot had another URL for their homeworld.

```text
starship 12
  ├─ pilots[] → person → homeworld → planet
  └─ films[]  → film
```

Here's the shape of the original work, with the DOM code removed. The snippets in the first few steps share this helper.

```javascript
async function get(url) {
  const response = await fetch(url)
  if (!response.ok) throw new Error("HTTP " + response.status)
  return response.json()
}

const ship = await get("https://swapi.dev/api/starships/12/")
for (const url of ship.pilots) {
  const pilot = await get(url)
  const planet = await get(pilot.homeworld)
  console.log(pilot.name, planet.name)
}
for (const url of ship.films) {
  const film = await get(url)
  console.log(film.title, film.director)
}
```

With P pilots and F films this version makes 1 + 2P + F reads. The page knows how to traverse every relationship. If the designer removes the homeworld column, deleting the markup alone leaves all those planet requests running.

Keep that version around. It's our comparison for step 16.

## 2. Run a query without an HTTP endpoint

The early HTML files imported GraphQL.js 16.9 as browser modules. Here and below the shorter imports assume a bundler. Look closely at the arguments to graphql.

```javascript
import { buildSchema, graphql } from "graphql"

const schema = buildSchema("type Query { hello: String! }")
const rootValue = { hello: () => "Hello world!" }
const result = await graphql({ schema, rootValue, source: "{ hello }" })
console.log(result.data.hello)
```

There is no server address. The library parses the string, checks it against the schema and executes it against objects we supplied. Open the Network panel. After loading the library, running this query needs zero network requests.

## 3. Break the example on purpose

Change the schema and query, but keep returning a string.

```javascript
const schema = buildSchema(`
  type Starship { name: String!, manufacturer: String! }
  type Query { starship(id: ID!): Starship }
`)
const rootValue = {
  starship(input, context, info) {
    console.log(input, context, info.fieldName)
    return "Hello world!"
  }
}
const source = '{ starship(id: "12") { name manufacturer } }'
console.log(await graphql({ schema, rootValue, source }))
```

The query is valid. The result is wrong. Execution tries to read name from the returned value. It can't supply a non-null name, so the nullable starship becomes null and errors contains the failing path. Change the return value to `{ name: "X-wing", manufacturer: "Incom" }` and rerun it.

Notice what we didn't implement. There is no resolver for name or manufacturer. GraphQL's default field resolver found properties with those names.

## 4. Replace the dummy object with one REST call

```javascript
const rootValue = {
  starship: ({ id }) => get("https://swapi.dev/api/starships/" + encodeURIComponent(id) + "/")
}
```

Leave the query alone. Inspect the raw REST response and then result.data. GraphQL returns the two selected fields even though the browser received the whole ship. A smaller result object doesn't imply a smaller network transfer.

In the original discussion I compared this with a C# Query class exposing a method like `Task<Starship> Starship(string id)`. Both versions receive arguments and produce an object. Moving the resolver to a server changes where it runs and what it can access. The browser still needs CORS permission for its own requests. Never put a privileged service credential in a frontend resolver.

## 5. A URL is a string until we teach the graph to follow it

Fetch a pilot instead. Initially the schema can expose the raw homeworld URL as a String. But what we want to ask is which planet the pilot comes from.

The first attempt kept homeworld as a string and added a nested homeplanet field. I tried putting a Pilot map beside the root functions.

```javascript
const rootValue = {
  pilot: ({ id }) => get("https://swapi.dev/api/people/" + id + "/"),
  Pilot: { homeplanet: () => console.log("Will this run?") }
}
```

It won't. The root object supplies fields for Query. After resolving pilot, execution looks for homeplanet on the **returned pilot**. It doesn't search an unrelated Pilot property on the root object.

You could attach a method to every returned pilot. I wanted the rule for following a relationship in one place, regardless of how we reached that pilot.

## 6. Introduce a build step in isolation

The original step 6 only printed Hello World from TypeScript. That was deliberate. Get module loading working before changing the resolver model.

```bash
npm install graphql@16 @graphql-tools/schema@10 dataloader@2
npx esbuild app.ts --bundle --servedir=. --outdir=build
```

Reference `build/app.js` from index.html. The development server serves static files. It doesn't answer GraphQL queries. The original dependencies are recorded alongside the TypeScript steps in the download.

## 7. Give each type a resolver map

```javascript
import { makeExecutableSchema } from "@graphql-tools/schema"

const typeDefs = `
  type Query { pilot(id: ID!): Pilot }
  type Pilot { name: String!, homeworld: String! }
`
const resolvers = {
  Query: {
    pilot: (parent, { id }, context, info) =>
      get("https://swapi.dev/api/people/" + id + "/")
  }
}
const schema = makeExecutableSchema({ typeDefs, resolvers })
```

Here the library attaches functions to the schema's fields. An explicit field resolver gets **parent, arguments, context and info**. The function-valued property we used in step 3 got three arguments because the default resolver called it as a method on its parent.

Try adding `Pilot: { name: pilot => pilot.name.toUpperCase() }` beside Query. Check where the name changes. Then remove the override and let the default resolver do its job again.

## 8. Resolve a planet from its parent

Change the schema to describe what the page needs.

```graphql
type Query { pilot(id: ID!): Pilot }
type Pilot { name: String!, homeworld: Homeworld! }
type Homeworld { name: String! }
```

Keep Query.pilot and add this map alongside Query.

```javascript
const Pilot = {
  homeworld: pilot => get(pilot.homeworld)
}
```

The REST object still holds a string. The GraphQL result now contains a nested object. The output of Query.pilot became the parent argument of Pilot.homeworld. No global current-pilot variable was necessary.

![A pilot and a planet take two reads in the local workshop](homeworld.png)

Open preset 08. Delete `homeworld { name }` and run again. Reads fall from two to one. Nothing else in the application needs to know that the page stopped showing planets.

## 9. Let the caller supply list arguments

The next experiment returned a list and accepted limit, offset and manufacturer.

```graphql
type Query {
  starships(limit: Int!, offset: Int!, manufacturer: String): [Starship!]!
}
```

```graphql
{
  starships(limit: 2, offset: 0, manufacturer: "Incom Corporation") {
    name
    manufacturer
  }
}
```

The original resolver copied these values into URLSearchParams and returned the results array from the REST response. Inspect the outgoing URL and the number of rows returned separately. A GraphQL argument doesn't give a REST service a new filtering capability. A real adapter must translate to supported parameters, implement the behavior locally over a complete dataset or reject unsupported combinations. Filtering just the first page can give a plausible but wrong answer.

## 10. Look at the selection before loading data

What if the underlying service supports a fields parameter? The original example inspected the query syntax tree in info. Here's the narrow version for direct scalar fields.

```javascript
function directFields(info) {
  const names = new Set()
  for (const node of info.fieldNodes) {
    for (const selection of node.selectionSet?.selections ?? []) {
      if (selection.kind === "Field") names.add(selection.name.value)
    }
  }
  return [...names]
}
```

For `{ label: name manufacturer }` the source fields are name and manufacturer. The alias label belongs to the response. Change the query to use a fragment and see why this helper is incomplete. It skips fragments, directives and nested dependencies.

Even a complete field collector needs a mapping. A request for a planet's name still needs the homeworld URL on its parent. The original fields parameter was illustrative. Check the data source before investing in projection logic.

## 11. Measure the waterfall

Step 1 awaited each film inside a loop. Try this instead.

```javascript
const films = await Promise.all(ship.films.map(get))
```

The original GraphQL timing experiment gave two sibling query fields a one-second delay each. With this root object and a schema exposing hello and world, time `{ hello world }`.

```javascript
const pause = () => new Promise(resolve => setTimeout(resolve, 1000))
const rootValue = {
  hello: async () => { await pause(); return "hello" },
  world: async () => { await pause(); return "world" }
}
```

Expect roughly one second when both timers overlap. Query siblings can make progress concurrently. A child still waits for its parent, and root mutation fields execute serially. Promise.all changes elapsed time without reducing the number of reads.

## 12. Follow a one-to-many relationship

A pilot has several ship URLs. Add `starships: [Starship!]!` to Pilot. Start with this field resolver.

```javascript
const Pilot = {
  homeworld: pilot => get(pilot.homeworld),
  starships: pilot => Promise.all(pilot.starships.map(get))
}
```

Ask for `pilot(id: "1") { name starships { name } }`. The list preserves the source order even if responses arrive out of order. The original example asked only for name. Try asking for class too. SWAPI calls that property starship_class, so exposing class requires a mapping such as `Starship: { class: ship => ship.starship_class }`.

Now ask about two pilots. If both fly the same ship, each invocation of Pilot.starships has its own Promise.all. Who notices the duplicate?

## 13. Take GraphQL out of the batching experiment

Before introducing another library into a resolver, run it alone. The original example queued IDs 1, 2 and 12 and used a manual scheduler so we could see exactly when the batch was sent. Here I've shuffled the returned rows and requested one duplicate.

```javascript
import DataLoader from "dataloader"

const pending = []
const loader = new DataLoader(async keys => {
  console.log("batch", keys)
  const rows = [{ id: 12, name: "twelve" }, { id: 1, name: "one" },
                { id: 2, name: "two" }]
  const byId = new Map(rows.map(row => [row.id, row]))
  return keys.map(id => byId.get(id) ?? null)
}, {
  batchScheduleFn: callback => pending.push(callback)
})

const tasks = [1, 2, 12, 1].map(id => loader.load(id))
for (const send of pending.splice(0)) send()
console.log(await Promise.all(tasks))
```

The batch sees three distinct keys. The caller gets four results, in caller order. Each key needs one result slot, even when an item is missing. Don't await the first load before dispatching the manually scheduled batch. It would be waiting for the very callback you haven't invoked yet.

## 14. Make the batch real with SQLite in the browser

The next HTML file used sql.js, a WebAssembly build of SQLite. It created an in-memory demo table and inserted the same three rows. The point was to see three calls to load become one database query without any GraphQL involved.

With an initialized sql.js database, replace the fixed rows in step 13 with a parameterized lookup.

```javascript
function byKeys(db, keys) {
  const marks = keys.map(() => "?").join(",")
  const stmt = db.prepare("SELECT id, name FROM demo WHERE id IN (" + marks + ")")
  const byId = new Map()
  try {
    stmt.bind([...keys])
    while (stmt.step()) {
      const row = stmt.getAsObject()
      byId.set(row.id, row)
    }
  } finally {
    stmt.free()
  }
  return keys.map(id => byId.get(id) ?? null)
}
```

Use `CREATE TABLE demo (id INTEGER PRIMARY KEY, name TEXT)` for this adaptation. SQL doesn't promise to return the rows in the order of an IN list. That's why we map back to the keys even when our test rows happen to arrive in order.

## 15. Why use DataLoader if we already have Promise.all?

That was the question I wanted the frontend lead to ask. The original exercise suggested changing the query from pilot 1 to pilots 1 and 4. The offline example deliberately gives those pilots a shared ship so the observation doesn't depend on today's SWAPI data.

```graphql
{
  a: pilot(id: "1") { starships { name } }
  b: pilot(id: "4") { starships { name } }
}
```

Create one loader per execution and pass it through context. Both parent resolvers now use the same cache.

```javascript
const ships = new DataLoader(keys => Promise.all(keys.map(get)))
const Pilot = {
  starships: (pilot, args, ctx) => pilot.starships.map(url => ctx.ships.load(url))
}
// Register Pilot in the resolver map before building schema.
const result = await graphql({ schema, source, contextValue: { ships } })
```

![Two pilots share a ship, leaving four source reads with DataLoader](shared-ships.png)

In preset 15 turn the loader off, then on. The response stays the same.

| Source work | Without loader | With loader |
| --- | ---: | ---: |
| Pilot reads | 2 | 2 |
| Ship reads | 3 | 2 |
| Total | 5 | 4 |

The shared ship appears under both pilots. Its URL is read once. The SWAPI adapter still fetches each distinct URL because it has no multi-get operation. Step 14 reduced three distinct lookups to one SQL statement. Step 15 removes repeated lookups. Those are different benefits.

A loader that lives forever can return stale data or cross account boundaries. The offline example creates a new one each time you press Run. Every execution starts cold.

## 16. Put the original page back together

This was the homework. Start at the ship again. Can the UI ask for the entire page in one operation without containing a single traversal loop for fetching data?

```graphql
{
  starship(id: "12") {
    name
    class
    manufacturer
    pilots {
      name
      homeworld { name }
    }
    films { title director }
  }
}
```

The missing piece is the reverse relationship. A pilot points to ships, and a ship points to pilots. The selection ends the traversal even when the underlying data is cyclic.

```javascript
const Starship = {
  class: ship => ship.starship_class,
  pilots: (ship, args, ctx) => ship.pilots.map(url => ctx.get(url)),
  films: (ship, args, ctx) => ship.films.map(url => ctx.get(url))
}
```

![Completed exercise showing the ship, two pilots, a shared planet and a film](ship-details.png)

Preset 16 is my reconstructed solution for the relationships. See workshop/app.js for the full schema, fixtures and resolver wiring. It uses GraphQL.js directly and attaches each resolver to its field, so you can see what the map in step 7 accomplishes. The local data is intentionally smaller than the original page. The original step 1 also displayed crew, capacity, pilot details, artwork and film descriptions.

Try three edits before closing it.

1. Remove films. The film read disappears.
2. Remove homeworld. Both pilot objects stay, but the shared planet read disappears.
3. Keep only the three ship fields. One source read remains.

The browser already knew how to call every underlying API in step 1. What changed was who decides which links to follow. The page describes the data it wants. Each resolver knows one relationship. That separation was useful even before anyone built a GraphQL server.

For a related experiment, see [prototyping a schema, checking queries and generating documentation in the browser](../../../2025/01/graphql-browser-workbench/README.md).
