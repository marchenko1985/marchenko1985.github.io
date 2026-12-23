# We could already ask for just those fields with OData

When people showed me how a GraphQL client could choose the fields it wanted and follow relationships in one request, the idea felt familiar. I had built a little résumé browser to demonstrate the same trick with OData v4.

The example I like most is the city dropdown. It needs to say **Kyiv (42)**. How many of those 42 résumés should the browser download to draw the dropdown? Zero.

## Ask for the count and none of the rows

This is the URL from the old jQuery page.

```http
GET /odata/Cities?$expand=Resume($count=true;$top=0)
```

The name `Resume` looks singular because that's what I called the collection property on City. The options inside the parentheses apply to that collection for each city. Setting the outer `$top` to zero instead would remove the cities themselves.

Here is an illustrative response with made-up data and the metadata URL omitted.

```json
{
  "value": [
    { "Id": 7, "Name": "Kyiv", "Resume@odata.count": 42, "Resume": [] },
    { "Id": 9, "Name": "Lviv", "Resume@odata.count": 12, "Resume": [] }
  ]
}
```

The browser built each label from the annotation. Counting `item.Resume.length` would have put a zero next to every city.

```js
const label = item.Name + ' (' + item['Resume@odata.count'] + ')';
```

The comparable GraphQL query could look like this if the API exposes a count field.

```graphql
{
  cities {
    id
    name
    resumeCount
  }
}
```

This is where the comparison gets interesting. OData defines what counting a related collection means. In GraphQL the schema designer decides whether a count is available and whether it is a field on City, a connection's `totalCount` or something else.

## Pick a city and change the shape of the response

The page made a second request when I selected a city. Here is the original query shape with a synthetic city ID and the spaces encoded.

```http
GET /odata/Resumes?$filter=CityId%20eq%207&$select=Id,Name,Speciality&$expand=City($select=Name),ResumeEducation($select=Name,Location)
```

Read it from the outside in.

- `$filter=CityId eq 7` narrows the résumés.
- `$select=Id,Name,Speciality` picks three properties of each résumé.
- `$expand` follows two relationships. Each has its own selection. I wanted the city's name and each school's name and location.

Here is one possible GraphQL equivalent. The old controller used a page size of ten.

```graphql
{
  resumes(cityId: 7, first: 10) {
    id
    name
    speciality
    city { name }
    resumeEducation { name location }
  }
}
```

Suppose the designer removes the education column. Delete `,ResumeEducation($select=Name,Location)` from the URL or remove the nested field in GraphQL. Neither change requires a new controller action. That was the point of the demo.

## What made this work in ASP.NET?

The project used .NET Framework 4.6.1, Entity Framework and Microsoft.AspNet.OData 6.0.0. Here is the relevant setup, condensed from the original Web API application.

```csharp
var builder = new ODataConventionModelBuilder();
builder.EntitySet<Resume>("Resumes");
builder.EntitySet<City>("Cities");

config.Filter().Expand().Select().OrderBy().MaxTop(null).Count();
config.MapODataServiceRoute("ODataRoute", "odata", builder.GetEdmModel());
```

The two collection actions were tiny. Each lived in its own controller with a `Storage` database context.

```csharp
// CitiesController
[EnableQuery]
public IQueryable<City> Get()
{
    return db.Cities;
}

// ResumesController
[EnableQuery(PageSize = 10, MaxTop = 100)]
public IQueryable<Resume> Get()
{
    return db.Resumes;
}
```

The important part was returning a query that Entity Framework could still translate. The OData layer could then add the client's options before execution. Calling `ToList()` first and wrapping the result in `AsQueryable()` would move the remaining work into application memory.

The two limits answer different questions. `PageSize` limits a response page. `MaxTop` limits the value the client may request with `$top`. To keep reading, follow the server's `@odata.nextLink` when present.

## What I would check before using it again

The original demo exposed database sets directly. In a real résumé search I'd first restrict the rows to those the caller may see and expose only approved fields through the model. That includes the navigation from City to résumés. A count can disclose the existence of records even when no names come back.

I'd also capture the SQL for the dropdown. An empty array saves response bytes. It says nothing about the cost of calculating 100 city counts.

I replayed both URLs against a reduced model with Microsoft.OData.Core 7.20.0. The parser put the count and zero limit on the nested expansion and recognized the city equality filter. I didn't rerun the original web app or database. The GraphQL examples are comparisons using an illustrative schema.

The overlap is quite specific. Both clients can describe a tree of fields. OData also gives the client a standard vocabulary for querying collections. With GraphQL I have to look at the schema to learn which arguments a particular field accepts.
