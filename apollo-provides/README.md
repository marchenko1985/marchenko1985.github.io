# How Apollo Federation uses @provides and @requires to plan subgraph calls

A review already had the article ID, title, account ID and username. Could the gateway use that copy of the data instead of calling Articles for the title and Accounts for the username?

The July 2021 demo had a useful accident. The username on the review differed from the username in Accounts. That gave me a way to tell which copy the gateway returned. In this reconstruction I deliberately use `cached` and `current` for the same account.

## Follow one query through three subgraphs

```graphql
query {
  reviews {
    article {
      title
      account { username }
    }
  }
}
```

With only an article ID in the Reviews schema, the gateway asked Reviews for the reference, Articles for the title and account reference, then Accounts for the username. Returning extra properties from the Reviews resolver alone didn't change the plan. The gateway needs to know which fields it can request on this path.

Here is the important part of the Reviews schema with that information added.

```graphql
type Review {
  article: Article! @provides(fields: "title account { username }")
}

type Article @key(fields: "id") {
  id: ID!
  title: String @external
  account: Account! @external
}

type Account @key(fields: "id") {
  id: ID!
  username: String @external
}
```

The directive belongs to **Review.article**. The field set starts at the returned Article, so username is nested under account. Reviews must actually supply the nested object. In the original resolver the shape was equivalent to this.

```javascript
function article(review) {
  return {
    id: review.articleId,
    title: review.articleTitle,
    account: { id: review.accountId, username: review.username }
  }
}
```

## Count the calls

The [runnable comparison](demo.cjs.txt) builds the three schemas in memory twice, with and without @provides and its external fields in Reviews. Each local data source records when the gateway calls it. The same review data is present in both runs. Save the file as `demo.cjs` in an empty directory and run these commands with Node.js. I used Node 24.

```sh
npm install @apollo/gateway@2.14.5 @apollo/composition@2.14.5 @apollo/subgraph@2.17.1 graphql@16.15.0
node demo.cjs
```

Each result line prints whether @provides was enabled, the subgraphs called and the result. These are the calls I observed, excluding schema composition.

| Selection | Without @provides | With @provides | Username with @provides |
| --- | --- | --- | --- |
| Review → article title and account username | Reviews → Articles → Accounts | Reviews | cached |
| Same selection plus article body | Reviews → Articles → Accounts | Reviews → Articles | cached |
| Direct article query for title and account username | Articles → Accounts | Articles → Accounts | current |

Adding body brought Articles back because the review had no copy of it. The direct article query never went through Review.article, so that path still used Accounts. These counts describe this query planner and schema. They don't measure network latency or prove every similar query will save two requests.

## What if Articles needs a username the client never requested?

An earlier experiment from July 2020 went in the other direction. Given an account, find articles that mention its username in the title. Filtering by author ID would answer a different question. Someone else could have written the article.

The original field was called `articlesWithAccountUsernameInTitle` and returned article objects. In the runnable comparison I shortened it to `mentions` and returned just the matching titles. Try this query.

```graphql
query {
  account {
    mentions
  }
}
```

Accounts knows the username. Articles knows the titles. Here is how Articles declares the extra input its resolver needs.

```graphql
type Account @key(fields: "id") {
  id: ID!
  username: String @external
  mentions: [String!]! @requires(fields: "username")
}
```

The field set in `@requires` starts at the **parent** Account. The gateway asks Accounts for the username along with the entity key, then passes those values to Articles in the entity representation. I logged the parent inside the resolver. Both runs printed the same input and returned the same title.

```text
Articles received {"__typename":"Account","id":"7","username":"current"}
```

```json
{"account":{"mentions":["Hello @current"]}}
```

The client never receives a separate username field. The gateway fetched it for the resolver. The demo uses a simple substring check against three titles, so it would also match a longer handle beginning with the same letters.

The difference is easiest to see by reading the two declarations aloud. With `@provides`, Reviews says “when I return this article, I can also supply these fields.” With `@requires`, Articles says “before you ask me for mentions, give me this account's username.” The second query starts in Accounts, so it never touches the cached username in Reviews.

## What changed since the original experiment?

The July 2021 demo used Federation 1 and Gateway 0.28.x. In the Federation 2 reconstruction, composition initially failed because Account.username was resolved from multiple subgraphs and defined as non-shareable in Accounts. I marked Account.username in Accounts and Article.title and Article.account in Articles with `@shareable`. Reviews uses `@external` because it supplies these fields only along the declared path. See Apollo's [@provides reference](https://www.apollographql.com/docs/graphos/schema-design/federated-schemas/reference/directives#provides).

## What should a rename do?

If a user renames their account and the review should show the new name immediately, a stale copy is a bug. The gateway trusts the supplied value. It doesn't compare it with Accounts. Test a rename through both query paths, including any permission checks applied by Accounts.

If the product wants the name as it appeared when the review was written, I would expose a separate field such as `usernameAtReviewTime`. That gives the historical value a clear meaning and keeps Account.username consistent.

## Does the route to a phone number matter?

An earlier experiment from October 2020 makes the scope of `@provides` easier to see. Dictionaries defined two ways to identify a phone.

```graphql
type Phone @key(fields: "id") @key(fields: "number") {
  id: ID!
  number: String!
}
```

Articles extended Phone using just the number as its key and declared `confirmed: Boolean!`. Accounts already had a copy of the confirmation flag. Here are the relevant parts of its Federation 1 schema.

```graphql
type Account @key(fields: "id") {
  id: ID!
  phone: Phone @provides(fields: "confirmed")
}

extend type Phone @key(fields: "id") @key(fields: "number") {
  id: ID! @external
  number: String! @external
  confirmed: Boolean! @external
}
```

The two keys describe how to identify the same phone. The promise to supply `confirmed` belongs specifically to `Account.phone`. A phone reached through another field gets no such promise from Accounts.

To replay this, give the same test number different confirmation flags in Accounts and Articles. Request `phone { number confirmed }` first through an account and then through an article. Inspect the gateway plan and the values together. Next remove `@provides`, recompose and repeat. Can Articles actually resolve a Phone reference containing only the number? The saved demo included confirmation flags on article data, but I found no recorded query plan proving that standalone lookup worked.

There's a modeling question before optimizing this join. If confirmation means “this account proved control of this number”, two accounts can legitimately disagree. I'd put that flag on the account–phone relationship. A shared Phone keyed by number would lose the identity of the account that did the verification.
