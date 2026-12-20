using System;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Net.Http.Json;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Http;
using Xunit;

namespace DemoTests;

// dotnet add package Microsoft.AspNetCore.Mvc.Testing
public class FakeRemoteServer
{
    [Fact]
    public async Task RemoteServerCanBeMocked()
    {
        // our dummy storage
        var storage = new List<Person>();

        // our fake server
        using var server = new WebHostBuilder().UseKestrel(options => options.Listen(System.Net.IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                if (context.Request.Method == HttpMethods.Get && context.Request.Path == "/people")
                {
                    await context.Response.WriteAsJsonAsync(storage);
                }
                else if (context.Request.Method == HttpMethods.Post && context.Request.Path == "/people")
                {
                    var person = await context.Request.ReadFromJsonAsync<Person>();
                    if (person == null)
                    {
                        context.Response.StatusCode = StatusCodes.Status400BadRequest;
                        await context.Response.WriteAsJsonAsync(new { message = "person is null" });
                    }
                    else
                    {
                        storage.Add(person);
                        context.Response.StatusCode = StatusCodes.Status201Created;
                    }
                }
                else
                {
                    context.Response.StatusCode = StatusCodes.Status404NotFound;
                    await context.Response.WriteAsync("Not found");
                }
            });

        }).Build();
        await server.StartAsync();
        // now we can pass this uri to what ever client
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First()); // http.BaseAddress = new Uri("http://localhost:8080");

        using var http = new HttpClient();
        http.BaseAddress = uri;

        // check that there is no people
        var list = await http.GetFromJsonAsync<IEnumerable<Person>>("/people");
        Assert.NotNull(list);
        Assert.Empty(list);

        // born person
        using var created = await http.PostAsJsonAsync("/people", new Person { Age = 7, Name = "Michael" });
        Assert.Equal(System.Net.HttpStatusCode.Created, created.StatusCode);

        list = await http.GetFromJsonAsync<IEnumerable<Person>>("/people");
        Assert.NotNull(list);
        Assert.NotEmpty(list);
        Assert.Equal(list.First().Name, "Michael");
    }
}

public record Person
{
    public string Name { get; init; } = "";
    public int Age { get; init; }
}
