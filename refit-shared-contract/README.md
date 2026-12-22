# Use one C# interface for a Refit client and ASP.NET Core routes

I wanted a caller to use a normal method, a server to be required to implement it and the route to be written once. The Refito experiment split those responsibilities across three projects.

- Contract held the DTO and an interface with Refit attributes.
- Client referenced Contract and registered a typed HTTP client. Refit generated the client implementation.
- Server referenced Contract and implemented the interface. At startup it read the GET attributes and registered handlers with MapGet.

The distinction matters. The server used reflection and a Reflection.Emit helper to build delegate types at startup. Only the client relied on Refit generation.

## The compiler caught the drift

The saved contract declared GetPersons(int limit) while the service still had GetPersons() and threw NotImplementedException. The list method also returned one Person. The archive stopped mid-experiment. Keeping the interface on the service class makes the missing parameter a compile error. Choosing the correct return shape still takes a human decision.

## Run both ends locally

This reconstruction puts both ends in one process. It uses standard delegate types for the two simple signatures. Run in a fresh directory with .NET 10 and replace Program.cs after the first two commands.

```sh
dotnet new web
dotnet add package Refit --version 8.0.0
dotnet run --no-launch-profile
```

```csharp
using System.Linq.Expressions;
using System.Reflection;
using Refit;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddSingleton<People>();
var app = builder.Build();
var service = app.Services.GetRequiredService<People>();

foreach (var method in typeof(IPeople).GetMethods())
{
    var get = method.GetCustomAttribute<GetAttribute>()
        ?? throw new NotSupportedException(method.Name);
    var argsTypes = method.GetParameters().Select(p => p.ParameterType).ToArray();
    var implementation = typeof(People).GetMethod(method.Name, argsTypes)!;
    var signature = Expression.GetDelegateType(argsTypes.Append(method.ReturnType).ToArray());
    app.MapGet(get.Path, implementation.CreateDelegate(signature, service));
}

app.Urls.Add("http://127.0.0.1:5086");
await app.StartAsync();
try
{
    var client = RestService.For<IPeople>("http://127.0.0.1:5086");
    Console.WriteLine(await client.ById(7));
    Console.WriteLine((await client.List(2)).Length);
}
finally { await app.StopAsync(); }

public record Person(int Id, string Name);

public interface IPeople
{
    [Get("/persons/{id}")] Task<Person> ById(int id);
    [Get("/persons")] Task<Person[]> List(int limit);
}

public class People : IPeople
{
    public Task<Person> ById(int id) => Task.FromResult(new Person(id, $"P{id}"));
    public Task<Person[]> List(int limit) => Task.FromResult(
        Enumerable.Range(1, Math.Clamp(limit, 0, 20)).Select(i => new Person(i, $"P{i}")).ToArray());
}
```

I got `Person { Id = 7, Name = P7 }` and then `2`. The first call exercised GET /persons/7 and the second GET /persons?limit=2. I pinned the tested version because the same RestService.For call failed to compile with Refit 18.2.1.

The server binds a delegate to the concrete method so ASP.NET Core can inspect its parameter names. C# permits the implementation to rename id to personId. That still satisfies the interface but breaks the route convention. Keep an HTTP test for each binding style.

This loop assumes public methods, simple GET paths and scalar inputs. Refit aliases, body binding, headers, authorization and error responses require explicit server decisions. For a small API, writing two MapGet calls directly may be easier. The useful part to keep either way is the compiler checking the implementation and a real client exercising it.
