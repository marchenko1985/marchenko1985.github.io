using System;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Json;
using System.Threading.Tasks;
using FluentAssertions;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using Newtonsoft.Json;
using Polly;
using Polly.Extensions.Http;
using Polly.Timeout;
using Xunit;

namespace HttpPolly;

public record Player
{
  public int Id { get; init; }
  public string Name { get; init; } = default!;
}

public class HandleNonJson
{
  [Fact]
  public async Task DemoSetupFirstResponseIsHtmlWithErrorSecondExpectedJson()
  {
    // Arrange
    var player = new Player { Id = 1, Name = "@mac" };
    var counter = 0;
    using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
    {
      app.Run(async context =>
      {
        counter += 1;
        if (counter == 1)
        {
          await context.Response.WriteAsync("<h1>Cloudflare Error Page</h1>");
        }
        else
        {
          await context.Response.WriteAsJsonAsync(player);
        }
      });

    }).Build();
    await server.StartAsync();
    var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());
    var http = new HttpClient();
    http.BaseAddress = uri;

    // Act & Assert
    var act = async () => await http.GetFromJsonAsync<Player>("/");
    await act.Should().ThrowAsync<System.Text.Json.JsonException>("first response has HTML instead of JSON with error from Cloudflare");

    var response = await http.GetFromJsonAsync<Player>("/");
    response.Should().BeEquivalentTo(player);
  }

  [Fact]
  public async Task RetryOnJsonDecodeFailureWrongWay()
  {
    // Arrange
    var player = new Player { Id = 1, Name = "@mac" };
    var counter = 0;
    using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
    {
      app.Run(async context =>
      {
        counter += 1;
        if (counter == 1)
        {
          await context.Response.WriteAsync("<h1>Cloudflare Captcha</h1>");
        }
        else
        {
          await context.Response.WriteAsJsonAsync(player);
        }
      });

    }).Build();
    await server.StartAsync();
    var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());
    var services = new ServiceCollection();
    services
      .AddHttpClient("demo", c => c.BaseAddress = uri)
      .AddPolicyHandler(Policy
        .Handle<System.Text.Json.JsonException>() // it wont work here because it happens outside
        .OrTransientHttpError()
        .RetryAsync(3));
    var provider = services.BuildServiceProvider();
    var factory = provider.GetRequiredService<IHttpClientFactory>();
    var http = factory.CreateClient("demo");

    // Act
    var act = async () => await http.GetFromJsonAsync<Player>("/");

    // Assert
    await act.Should().ThrowAsync<System.Text.Json.JsonException>("polly http extensions are just message handlers inside, and parsing response happens outside");
    counter.Should().Be(1, "that's why it was not catched and retried");
  }

  [Fact]
  public async Task RetryOnJsonDecodeFailureRightWay()
  {
    // Arrange
    var player = new Player { Id = 1, Name = "@mac" };
    var counter = 0;
    var innerRetriesCount = 0;
    var outerRetriesCount = 0;
    using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
    {
      app.Run(async context =>
      {
        counter += 1;
        if (counter == 1)
        {
          await context.Response.WriteAsync("<h1>Cloudflare Captcha</h1>");
        }
        else
        {
          await context.Response.WriteAsJsonAsync(player);
        }
      });

    }).Build();
    await server.StartAsync();
    var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());
    var services = new ServiceCollection();
    services
      .AddHttpClient("demo", c => c.BaseAddress = uri)
      .AddPolicyHandler(HttpPolicyExtensions
        .HandleTransientHttpError() // even so we added this retry it will do nothing in this example
        .RetryAsync(3, (_, _) => innerRetriesCount += 1));
    var provider = services.BuildServiceProvider();
    var factory = provider.GetRequiredService<IHttpClientFactory>();
    var http = factory.CreateClient("demo");

    // outer policy, aka can be applied to anything, not only to http
    var outerRetry = Policy.Handle<System.Text.Json.JsonException>().RetryAsync(3, (_, _) => outerRetriesCount += 1);

    // Act
    var response = await outerRetry.ExecuteAsync(async () => await http.GetFromJsonAsync<Player>("/"));

    // Assert
    response.Should().BeEquivalentTo(player);
    counter.Should().Be(2, "we did 2 requests in total, first - failed because it was not JSON, second - succeed");
    innerRetriesCount.Should().Be(0, "http retry policy did nothig - it is not aware of what happens outside");
    outerRetriesCount.Should().Be(1, "first request was original and failed, we have 3 more retry attempts, first one was successful");
  }
}
