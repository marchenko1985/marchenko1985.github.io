# One résumé, several GraphQL views and a hidden email address

A visitor can read the title of a résumé. The owner can also read the contact information. How should the client tell the difference between a missing email and a deliberately hidden one?

I tried two approaches in the résumé playground. Hot Chocolate exposed the same C# entity through different object types. In GraphQL.js I tried unions at different levels of the response. A separate Hasura experiment ran into a related question about the shape of a PostgreSQL function result.

## A field the client didn't request can still be necessary

The .NET prototype named the two object types ResumeAnon and ResumeAdmin. Both described the same Resume entity. Explicit binding let each type choose its fields. The public view used a nullable email resolver.

```csharp
descriptor.BindFieldsExplicitly();
descriptor.Field(x => x.Id).Type<NonNullType<IdType>>();
descriptor.Field(x => x.Title).Type<NonNullType<StringType>>();
descriptor.Field(x => x.UserId).IsProjected();
descriptor.Field(x => x.Email).Resolve(ResolveNullableEmail).Type<StringType>();
```

The key line is `IsProjected()`. The client can ask for title and email without selecting the owner's ID. The resolver still needs that ID to compare with the authenticated viewer. Check the generated SQL for **both** the ownership column and the data the custom resolver needs. A resolver that reads an unloaded property can make a valid email look absent.

Projection and exposure are separate decisions. Explicitly binding UserId also puts it in the GraphQL schema. If it must stay private, project it into a server-side model and expose only the public fields. For a private list, the prototype also filtered by owner in the database query before pagination. Filtering afterwards can leak counts or return half-empty pages.

The demo simulated identities with a header and name prefixes. In an application I'd take the viewer and privileges from authenticated server context and enforce access on every path to the object. A type named ResumeAdmin doesn't protect the root field that returns it.

## When null loses information

If the UI should display an unlock action, a restricted contact is an expected result. GraphQL unions need object members, so even the allowed string gets a wrapper.

```graphql
type Resume { title: String!, email: Email! }
type EmailAllowed { value: String! }
type EmailRestricted { reason: String! }
union Email = EmailAllowed | EmailRestricted
```

```graphql
{
  resume {
    title
    email {
      __typename
      ... on EmailAllowed { value }
      ... on EmailRestricted { reason }
    }
  }
}
```

A visitor gets the title and an EmailRestricted result. The email value never enters that response. If an authorized person can have no email on file, add a third case or make the allowed value nullable. If disclosing the existence of contact data is itself sensitive, return the same restricted result regardless of whether the data exists.

[Save the runnable example as demo.mjs](demo.mjs.txt). In an empty directory run `npm install graphql@16.11.0` and `node demo.mjs`. I tested a visitor, another user, the owner and a privileged user against the same synthetic row. The first two received EmailRestricted and the latter two EmailAllowed. The test checks the serialized response for accidental disclosure.

I also tried unions around an entire résumé and around a collection. I'd put the union at the smallest level where the UI actually makes a decision. A hidden email shouldn't force a client to discard the rest of the résumé. If the whole document is unavailable, a result such as `Resume | NotFound | NotAuthorized` can make more sense, provided the caller may know that it exists.

## What happened with Hasura?

The separate PostgreSQL playground tried exposing a login function returning JSON. Hasura's tracked-function interface needed a row shape. The archived SQL switched to a standalone composite type and `RETURNS SETOF login_result`. I found no evidence that Hasura tracked it successfully. A standalone composite type isn't a tracked table.

For Hasura GraphQL Engine v2 I'd first test the mapping with a harmless, empty result table and a stable function. This is a proposed compatibility check.

```sql
CREATE TABLE public.resume_preview (title text NOT NULL);
CREATE FUNCTION public.preview_title(input_title text)
RETURNS SETOF public.resume_preview
LANGUAGE sql STABLE AS $$
  SELECT input_title;
$$;
```

Track the table first, then the function. Inspect the generated schema and confirm the function returns one row even though the table stays empty. Check permissions as the intended role. This only demonstrates a return shape. It doesn't implement authentication or the email policy above.

The original login function was volatile, which also affects whether Hasura exposes it as a mutation. I'd check the [tracked function requirements](https://hasura.io/docs/2.0/schema/postgres/custom-functions/) for the deployed version. The [PostgREST experiment](../../../2026/04/postgrest-as-backend/README.md) covers exposing database functions over HTTP.
