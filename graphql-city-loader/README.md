# Why a GraphQL DataLoader still made one HTTP request per city

I wanted to list cities and show vacancies under each one. The existing REST search accepted a single city ID. GraphQL made the screen easy to describe.

```graphql
{
  cities {
    id
    name
    vacancies { name }
  }
}
```

How many requests would that take for 20 cities? I found two different answers in my old GraphQL.NET demo, depending on where I counted.

## Collect the keys

The demo registered `AddDataLoader()` and injected an `IDataLoaderContextAccessor` into the city graph type. Here is the field definition with shorter variable names.

```csharp
Field<ListGraphType<VacancyType>>(
    "vacancies",
    resolve: context =>
    {
        var loader = accessor.Context
            .GetOrAddCollectionBatchLoader<int, Vacancy>(
                "GetByCityId", repository.GetByCityId);
        return loader.LoadAsync((int)context.Source.Id);
    });
```

Every city asks for the same named loader within the operation. Returning the pending result lets sibling resolvers queue their keys before dispatch. A collection loader fits because each key can have zero or more vacancies.

## Count at the HTTP boundary

Here is the shape of the original repository method, with the synchronous REST call shortened to a helper.

```csharp
public Task<ILookup<int, Vacancy>> GetByCityId(IEnumerable<int> ids)
{
    var results = new Dictionary<int, IEnumerable<Vacancy>>();
    foreach (var id in ids)
        results.Add(id, SearchVacancies(cityId: id));

    var lookup = results
        .SelectMany(p => p.Value.Select(job => (city: p.Key, job)))
        .ToLookup(x => x.city, x => x.job);
    return Task.FromResult(lookup);
}
```

For 20 distinct cities dispatched together, that is one invocation of the repository and 20 sequential POSTs to `/vacancy/search`, plus the initial city lookup. Wrapping the result in a task happens after the last response arrives. Those counts follow from the loop. I didn't record timings.

The useful detail is how the code keeps the requested city ID alongside each result. If a search returns no jobs, indexing the lookup with that ID yields an empty sequence. If the same vacancy matches two searches, both cities keep it.

## What I would change

With a bulk API that returns each matching city–vacancy pair, the replacement could look like this.

```csharp
public async Task<ILookup<int, Vacancy>> GetByCityId(IEnumerable<int> ids)
{
    var matches = await client.SearchManyAsync(ids.Distinct().ToArray());
    return matches.ToLookup(x => x.CityId, x => x.Vacancy);
}
```

Check the pagination contract first. The first ten jobs **per city** and the first ten jobs across all cities give different screens. With only the single-city endpoint, bounded concurrency can reduce waiting time while keeping the request count unchanged.

To test this, request cities 7 and 9 twice using two aliases for the same field. Let 7 have two jobs and 9 have none. Log the keys at dispatch and count outgoing requests separately. With a shared request cache and one dispatch, expect two distinct keys, two searches in the old implementation, and one in the bulk version. Both aliases should return the same two jobs for 7 and an empty list for 9.
