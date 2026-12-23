# One Dgraph review, two authors? Testing an inverse relationship

In 2020 I saved a small Dgraph schema for products, customers and reviews. The appeal was how little I had to write. Declare the relationships and search indexes, upload the schema, and the database provides a GraphQL API.

When I tried it again, creating and searching reviews worked immediately. The interesting case was correcting the author of a review. On Dgraph v23.1.0 the result depended on whether the new author already existed.

## Start with the original schema

Save this as `schema.graphql`. A review points to one product and one customer. The two `@hasInverse` directives let us follow those links back from either end.

```graphql
type Product {
  productID: ID!
  name: String @search(by: [term])
  reviews: [Review] @hasInverse(field: about)
}

type Customer {
  username: String! @id @search(by: [hash, regexp])
  reviews: [Review] @hasInverse(field: by)
}

type Review {
  id: ID!
  about: Product!
  by: Customer!
  comment: String @search(by: [fulltext])
  rating: Int @search
}
```

Dgraph assigns the product and review IDs. The customer has a unique username that we can supply ourselves. That distinction matters when an update mentions a username Dgraph hasn't seen before.

I used a disposable local instance. Run the first command in one terminal and wait for the server to become healthy before posting the schema from another.

```sh
docker run --rm -p 127.0.0.1:18084:8080 dgraph/standalone:v23.1.0
```

```sh
curl -sS http://127.0.0.1:18084/admin/schema --data-binary @schema.graphql
```

Send each operation below to `http://127.0.0.1:18084/graphql`. For example, save the first mutation as `operation.graphql` and run the following command.

```sh
curl -sS http://127.0.0.1:18084/graphql -H 'Content-Type: application/graphql' --data-binary @operation.graphql
```

## Create one review and find it three ways

The following operations are from my replay. Start with an empty database and run this mutation once.

```graphql
mutation {
  addReview(input: [{
    by: { username: "ada" }
    about: { name: "Stage Piano" }
    comment: "The weighted keys feel great"
    rating: 5
  }]) {
    review { id by { username } about { productID } }
  }
}
```

The mutation returned review ID `0x3` and product ID `0x2` in my run. Keep your review ID for the update.

```graphql
query {
  getCustomer(username: "ada") {
    reviews { id about { name } }
  }
  queryProduct(filter: { name: { allofterms: "piano" } }) {
    reviews { id by { username } }
  }
  queryReview(filter: {
    comment: { alloftext: "weighted keys" }
    rating: { ge: 4 }
  }) {
    id rating comment
  }
}
```

All three paths returned review `0x3`. The first uses the unique username. The second finds a product by a term in its name. The third combines a full-text search with a minimum rating. I didn't write a resolver or populate the two inverse lists separately.

## Change the author and check both directions

Use the ID from your mutation. Leave Grace out of the database for this first attempt.

```graphql
mutation {
  updateReview(input: {
    filter: { id: ["0x3"] }
    set: { by: { username: "grace" } }
  }) {
    review { id by { username } }
  }
}
```

The response showed Grace as the author. I would have missed the problem if I had stopped there. Ask each customer for their reviews in a separate request.

```graphql
query {
  before: getCustomer(username: "ada") { reviews { id } }
  after: getCustomer(username: "grace") { reviews { id } }
}
```

Both customers still listed the same review.

```json
{"data":{"before":{"reviews":[{"id":"0x3"}]},"after":{"reviews":[{"id":"0x3"}]}}}
```

Adding `by { username }` inside both review lists returned `grace` in both places. There was one review with one forward link. The old customer's inverse list still included it.

## Change just one thing

Repeat with a fresh pair of usernames and a new review. This time create the destination customer before updating the review.

```graphql
mutation { addCustomer(input: [{username: "grace2"}]) { numUids } }
```

For example, use `ada2` in the original mutation and `grace2` in the update. Substitute both names in the verification query.

| Destination customer | Old customer's list | New customer's list |
|---|---|---|
| Created inside the update | Still contained the review | Contained the review |
| Created before the update | Empty | Contained the review |

I repeated each case with three fresh pairs and got the same split every time. This is a result from the replay on v23.1.0. I don't have a result from the original 2020 installation or a root cause. Before relying on inverse updates in another version, I'd keep both cases as regression tests.
