# Generate a typed .NET GraphQL client with Strawberry Shake

A misspelled `tittle` field failed the build before the app sent a query. That was the main benefit of keeping the schema and operations in the client project.

```bash
mkdir demo
cd demo
dotnet new web
dotnet add package StrawberryShake.Transport.Http
dotnet add package StrawberryShake.CodeGeneration.CSharp.Analyzers
```

With the GraphQL CLI installed, run `dotnet graphql init https://example.org/graphql -n DraculaClient` against your endpoint. Commit the downloaded schema and `.graphqlrc.json` so the build can validate operations offline. Save this operation in `GetPublishedVacancies.graphql`.

```graphql
query GetPublishedVacancies($keywords: String!) {
  publishedVacancies(
    filter: { keywords: $keywords }
    pagination: { count: 3 }
  ) {
    items {
      id
      title
    }
  }
}
```

Run `dotnet build`, register `AddDraculaClient()` and configure its HTTP endpoint. The generated interface exposes the operation directly.

```csharp
app.MapGet("/vacancies", ([FromServices] IDraculaClient client) => client.GetPublishedVacancies.ExecuteAsync("PHP"));
```

After a server change, run `dotnet graphql update` and review the schema diff. In 2022 Rider also wanted `.graphqlconfig` for editor support. I usually disabled `emitGeneratedCode` to avoid files in the project, but enabling it helped diagnose missing generated types in Visual Studio on Windows.

![Strawberry Shake client setup and generated operation, step 1](image-20220905-064955.png)

![Strawberry Shake client setup and generated operation, step 2](image-20220905-073118.png)

## A different language per operation

```graphql
query GetCity($id: ID!) {
  city(id: $id) {
    name
  }
}
```

For city ID `1` the server returned `Киев` by default. Parallel calls with `Accept-Language` set to `en` and `uk` returned `Kiev` and `Київ`. The [example](Language.cs) uses an `AsyncLocal` value scoped to the operation and restores it on exit. This relies on HTTP configuration running for each operation. If the client is shared, put language or authorization headers on each request via a handler. Changing shared defaults can mix callers. [Original discussion](https://github.com/ChilliCream/hotchocolate/issues/3467#issuecomment-942017053)
