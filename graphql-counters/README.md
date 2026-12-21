# How many GraphQL fields do we need for a dashboard full of counters?

Every redesign of the dashboard seemed to need another resolver. First we wanted the number of applications by platform. Then we wanted a monthly series for mobile and a breakdown by application type. The underlying collection hadn't changed. What varied was the filter and the list of fields after GROUP BY.

I tried a flat collection of job applications, several GraphQL schemas, an in-memory Apollo resolver and sketches for translating filters to EF Core and Elasticsearch. The version I'd start from again took an array of independent questions. Each answer had a label, a total and a list of groups.

## Two questions in one operation

This is a reduced version of the final schema. The examples use invented applications. The original also supported gender, salary ranges and dates.

```graphql
enum Platform { DESKTOP MOBILE }
enum Type { PROF ATTACH }
type Query { appliesCounters(queries: [QueryInput!]!): [Answer!]! }
input QueryInput { alias: String!, groupBy: GroupBy, where: Where }
input GroupBy { byPlatform: Boolean, byType: Boolean, byMonth: Boolean }
input Where { or: [Clause!]! }
input Clause { and: [Condition!]! }
input Condition @oneOf { platform: PlatformFilter, type: TypeFilter }
input PlatformFilter { eq: Platform! }
input TypeFilter { eq: Type! }
type Answer { alias: String!, nodes: [GroupNode!]!, total: Int! }
type GroupNode { groupedBy: [GroupedBy!]!, count: Int! }
union GroupedBy = ByPlatform | ByType | ByMonth
type ByPlatform { platform: Platform! }
type ByType { type: Type! }
type ByMonth { month: String! }
```

```graphql
{
  appliesCounters(queries: [
    { alias: "mix", groupBy: { byPlatform: true, byType: true } }
    { alias: "mobile", groupBy: { byMonth: true },
      where: { or: [{ and: [{ platform: { eq: MOBILE } }] }] } }
  ]) {
    alias
    total
    nodes {
      count
      groupedBy {
        __typename
        ... on ByPlatform { platform }
        ... on ByType { type }
        ... on ByMonth { month }
      }
    }
  }
}
```

The alias here is a value the client sends and gets back. It lets the UI match each result to a chart. GraphQL field aliases would also work for a fixed dashboard. The array was convenient when the UI built a variable number of questions from controls.

A row in the first chart can have **both** a platform and a type. That's why groupedBy is a list of union members. One union value alone could only describe one dimension. The second chart gets a month without also carrying a collection of null platform and type fields.

## An executable example

Install GraphQL.js 16.12 or later with OneOf support. Save the two blocks above as schema.graphql and query.graphql, then run this as demo.mjs in Node 22. The resolver uses the same JSON grouping trick as the prototype.

```javascript
import { readFileSync } from "node:fs"
import { buildSchema, graphql } from "graphql"

const rows = [
  { platform: "MOBILE", type: "PROF", date: "2024-10-31T23:30:00Z" },
  { platform: "MOBILE", type: "ATTACH", date: "2024-11-01T09:00:00Z" },
  { platform: "DESKTOP", type: "PROF", date: "2024-11-02T09:00:00Z" }
]

function answer({ alias, groupBy, where }) {
  const clauses = where?.or ?? []
  const filtered = rows.filter(row => !clauses.length || clauses.some(clause =>
    clause.and.every(test => test.platform
      ? row.platform === test.platform.eq
      : row.type === test.type.eq)
  ))
  const groups = Object.groupBy(filtered, row => {
    const key = []
    if (groupBy?.byPlatform) key.push({ __typename: "ByPlatform", platform: row.platform })
    if (groupBy?.byType) key.push({ __typename: "ByType", type: row.type })
    if (groupBy?.byMonth) {
      const month = new Date(row.date).toISOString().slice(0, 7)
      key.push({ __typename: "ByMonth", month })
    }
    return JSON.stringify(key)
  })
  const nodes = Object.entries(groups).map(([key, items]) => ({
    groupedBy: JSON.parse(key), count: items.length
  }))
  return { alias, nodes, total: filtered.length }
}

const result = await graphql({
  schema: buildSchema(readFileSync("schema.graphql", "utf8")),
  source: readFileSync("query.graphql", "utf8"),
  rootValue: { appliesCounters: ({ queries }) => queries.map(answer) }
})
console.log(JSON.stringify(result, null, 2))
```

Expect three groups of one for mix. Mobile has two applications, one in October and one in November. The key is assembled in a fixed order, so two rows with the same dimensions produce the same string. Serializing an actual Date loses its type on the way back. The original resolver had to repair that. For a monthly chart I'd keep the explicit UTC year-month string and agree on the reporting time zone up front.

## Where the prototype got awkward

* The filter was OR across clauses and AND inside each clause. An empty OR meant no filtering. An empty AND matches everything, so reject empty clauses if a form can submit them accidentally. The original schema advertised an enum **in** operator while the final in-memory loop only checked equality for those fields. This version leaves it out.
* The original salary ranges included both endpoints. A salary of 500 matched both 100–500 and 500–1000. Both labels ended up in the same composite key. That produces a third group. I'd use non-overlapping half-open ranges and define a bucket for missing or unmatched salaries.
* A month with no rows disappears. A chart expecting zeroes needs a calendar to fill the gaps. A request with no dimensions and some matches produces a single group with an empty key.
* One GraphQL request still means one scan per question here. At database scale, translate each allowed dimension and predicate to a known expression and aggregate there. Limit questions and group cardinality. Keep a shared authorization predicate outside the client-controlled OR.

For the first chart the database only needs a small result.

```sql
SELECT platform, application_type, COUNT(*) AS n
FROM applications
GROUP BY platform, application_type;
```

The contract is the reusable part. A new combination of existing dimensions needs a different input. A genuinely new dimension still needs a schema member, grouping logic and a client fragment.
