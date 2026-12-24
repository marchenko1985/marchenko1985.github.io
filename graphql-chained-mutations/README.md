# Chaining two GraphQL mutations when the second needs the first result

I wanted to create an account and publish its first article in one GraphQL call. The accounts service generated the ID that the articles service required.

GraphQL executes top-level mutation fields in order. That sounds promising until you try to fill in `accountId`. Variables come from the caller, and an alias only names a field in the response. Neither lets the second field read the result of the first.

In October 2020 I added a third service called `chain` to an Apollo Federation demo. The client could then send this single operation.

```graphql
mutation {
  addAccountAndArticle(
    name: "Ada"
    username: "ada"
    title: "First post"
    body: "Hello"
  )
}
```

## Call the gateway from a resolver

Apollo Gateway on port 4000 routed the outer mutation to `chain` on 4003. Its resolver called the same gateway twice. The gateway routed `addAccount` to port 4001 and `addArticle` to 4002. Each inner operation selected a different field, so neither called the outer resolver again.

The original resolver hardcoded "hello" and "world" in both inner calls and returned a Boolean. This reconstruction passes the caller's values through and checks each response. It assumes a server runtime with `fetch`.

```js
async function call(query, variables) {
  const res = await fetch("http://localhost:4000/graphql", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ query, variables })
  });
  if (!res.ok) throw new Error("Gateway HTTP " + res.status);
  const { data, errors } = await res.json();
  if (errors?.length) throw new Error(errors[0].message);
  return data;
}

async function addAccountAndArticle(_, { name, username, title, body }) {
  const { addAccount } = await call(`
    mutation Create($name: String!, $username: String!) {
      addAccount(name: $name, username: $username) { id }
    }`, { name, username });

  if (addAccount?.id == null) throw new Error("Missing account ID");

  const { addArticle } = await call(`
    mutation Publish($accountId: ID!, $title: String!, $body: String!) {
      addArticle(accountId: $accountId, title: $title, body: $body) { id }
    }`, { accountId: addAccount.id, title, body });

  if (addArticle?.id == null) throw new Error("Missing article ID");
  return true;
}
```

Register that function under `Mutation.addAccountAndArticle` in the third service, with four required string arguments and a Boolean result. The important line is `accountId: addAccount.id`. Ordinary JavaScript carries the value between operations. Federation makes all three mutations available at one endpoint.

## What happens if the second call fails?

Try stopping the articles service after the gateway has loaded the schema. The account can still be created. Retrying the entire mutation could create a second account or hit a duplicate username. A timeout is trickier still because the article might already exist.

The demo had no recovery mechanism. For a real workflow I'd give the request a stable operation ID, persist the account ID against it and make both writes idempotent. A retry could then resume at the article step even if the client never received the first response.
