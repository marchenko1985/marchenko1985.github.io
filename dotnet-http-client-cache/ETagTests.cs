using System;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Threading.Tasks;

using FluentAssertions;

using HttpCache;

using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Net.Http.Headers;

using Xunit;

namespace Tests;

public class EntityTagTests
{
    [Fact]
    public async Task ShouldRespectEntityTag()
    {
        // Arrange
        var counter = 0;
        var responsesWithoutBody = 0;
        using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                counter += 1;
                if (context.Request.Headers.IfNoneMatch.Contains("\"test\""))
                {
                    context.Response.StatusCode = 304;
                    responsesWithoutBody += 1;
                    return;
                }
                context.Response.Headers.Add(HeaderNames.ETag, new EntityTagHeaderValue("\"test\"").ToString());;
                await context.Response.WriteAsync("Hello World");
            });
        }).Build();
        await server.StartAsync();
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());

        var services = new ServiceCollection();
        services.AddDistributedMemoryCache();
        services.AddSingleton<EntityTagDelegatingHandler>();
        services
            .AddHttpClient("demo", c => c.BaseAddress = uri)
            .AddHttpMessageHandler<EntityTagDelegatingHandler>();
        var provider = services.BuildServiceProvider();
        var factory = provider.GetRequiredService<IHttpClientFactory>();
        var httpClient = factory.CreateClient("demo");

        // Act & Assert
        var response = await httpClient.GetAsync("/");
        response.Should().BeSuccessful();
        counter.Should().Be(1);
        response.Headers.ETag.Should().NotBeNull();
        response.Headers.ETag!.Tag.Should().Be("\"test\"");

        response = await httpClient.GetAsync("/");
        response.Should().BeSuccessful();
        counter.Should().Be(2, "request still made");
        responsesWithoutBody.Should().Be(1, "but we did not serve body");
        var str = await response.Content.ReadAsStringAsync();
        str.Should().Be("Hello World", "response is taken from cache even so our backend did not return anything");
    }
}
