# Fetch only the MongoDB fields a GraphQL query needs in Go

A movie list might need only the title and year. If the resolver calls `Find` without a projection, MongoDB also sends the plot, cast and any other stored fields to the Go process. GraphQL drops those fields later. I wanted to move that choice into the database query.

For a flat object with a known mapping, the resolver already has enough information. Walk the selected fields, translate schema names to BSON keys and pass the resulting inclusion map to `SetProjection`. This reduces the document returned to the client driver. It says nothing about how much data the storage engine reads.

## Follow one request

```graphql
query {
  movies { display: title }
  movies { ...Release }
}
fragment Release on Movie { year }
```

Both selections share the same response key. With `graphql-go/graphql` v0.8.1 the resolver receives both nodes in `p.Info.FieldASTs`. The first node's field name is `title`. Its alias `display` only changes how the result appears in the JSON response. The second node points into `p.Info.Fragments`.

The projection should be `{"title":1,"year":1,"_id":0}`. MongoDB normally includes `_id` with an inclusion projection. Set it to zero unless the query asks for `id` or another resolver needs it.

## Where the original demo fell short

The August 2026 demo walked only `FieldASTs[0]`. It expanded named fragments but didn't handle inline fragments. The resolver also discarded the error from the projection builder. That made it hard to tell whether a small GraphQL response actually came from a small database result.

The [reconstructed projection example](main.go) walks every root selection, follows both kinds of fragment and returns an error for an unmapped field. It runs real GraphQL queries against a resolver that prints the projection and returns an empty list. To run it, save `main.go` in a new directory with Go 1.26 installed.

```bash
go mod init example.com/projection
go get github.com/graphql-go/graphql@v0.8.1
go run main.go
```

These are the five cases I ran. The number before each map is the number of root field nodes seen by the resolver.

| Selection | Resolver output |
| --- | --- |
| `movies { display: title }` | `1 map[_id:0 title:1]` |
| Named fragment selecting `id year` | `1 map[_id:1 year:1]` |
| `movies { ... on Movie { year } }` | `1 map[_id:0 year:1]` |
| `movies { title } movies { year }` | `2 map[_id:0 title:1 year:1]` |
| `movies { __typename }` | `1 map[_id:1]` |

## Why request an ID for a type name?

GraphQL can supply `__typename` without reading a stored field. The resolver still needs one result per matching movie. If the mapping has no stored fields and I simply exclude `_id`, MongoDB interprets that as an exclusion projection. It sends everything else.

I tested the five maps separately in MongoDB 7.0.50. Here is the control case in `mongosh` with an isolated scratch collection.

```js
db.movies.insertOne({_id: 1, title: "Dune", year: 1984, plot: "Long text"})
db.movies.findOne({}, {_id: 0})
// { title: 'Dune', year: 1984, plot: 'Long text' }
db.movies.findOne({}, {_id: 1})
// { _id: 1 }
db.movies.findOne({}, {title: 1, year: 1, _id: 0})
// { title: 'Dune', year: 1984 }
```

## Wire it into the resolver

The original demo used the MongoDB Go driver v2.8.0. With `movies` as the collection, replace the start of the resolver with this fragment and keep the existing cursor decoding.

```go
fields, err := projection(p.Info)
if err != nil {
    return nil, err
}
cursor, err := movies.Find(p.Context, bson.M{}, options.Find().SetProjection(fields))
if err != nil {
    return nil, err
}
defer cursor.Close(p.Context)
```

To check the actual command, attach a monitor to the client options before connecting. This reduced version logs only the projection from a test query.

```go
monitor := &event.CommandMonitor{
    Started: func(_ context.Context, e *event.CommandStartedEvent) {
        if e.CommandName == "find" {
            log.Print(e.Command.Lookup("projection"))
        }
    },
}
clientOptions := options.Client().SetMonitor(monitor)
```

I tested the GraphQL and database halves independently. The linked program assumes one concrete Movie type and includes fields behind conditional directives even if they might be skipped. For a computed field like `fullName`, map it to all its dependencies. For nested objects, decide which BSON paths the child resolvers need. Keep authorization separate from projection.
