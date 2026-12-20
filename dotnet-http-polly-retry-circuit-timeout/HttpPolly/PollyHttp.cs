using System;
using System.Diagnostics;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Threading.Tasks;
using FluentAssertions;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using Polly;
using Polly.CircuitBreaker;
using Polly.Extensions.Http;
using Polly.Timeout;
using Xunit;

namespace HttpPolly;

public class PollyHttp : IAsyncLifetime
{
    private const string Name = "FakeServerClient";
    private IWebHost _server = default!;
    private HttpClient _client = default!;
    private Uri _uri = default!;

    private int _handledEventsAllowedBeforeBreaking = 2;

    public void ConfigureServices(IServiceCollection services)
    {
        services
            .AddHttpClient(Name, c => c.BaseAddress = _uri)
            .AddPolicyHandler(Policy
                .Handle<TimeoutRejectedException>()
                .OrTransientHttpError()
                .WaitAndRetryAsync(new[]
                {
                    TimeSpan.FromSeconds(0),
                    TimeSpan.FromSeconds(0),
                    TimeSpan.FromSeconds(0),
                }))
            .AddPolicyHandler(Policy
                .Handle<TimeoutRejectedException>()
                .OrTransientHttpError()
                .CircuitBreakerAsync(_handledEventsAllowedBeforeBreaking, TimeSpan.FromSeconds(5)))
            .AddPolicyHandler(Policy
                .TimeoutAsync<HttpResponseMessage>(TimeSpan.FromSeconds(1)));
    }

    [Fact]
    public async Task ShouldRetryConfiguredNumberOfTimes()
    {
        // Arrange
        _handledEventsAllowedBeforeBreaking = 100;
        var counter = 0;
        await InitializeServer(context =>
        {
            counter += 1;
            context.Response.StatusCode = 500;
            return Task.CompletedTask;
        });

        // Act
        await _client.GetAsync("/");

        // Assert
        counter.Should().Be(4, "1 is our initial request, then 3 retry attempts");
    }
    
    [Fact]
    public async Task ShouldCircuit()
    {
        // Arrange
        var counter = 0;
        await InitializeServer(context =>
        {
            counter += 1;
            context.Response.StatusCode = 500;
            return Task.CompletedTask;
        });

        // Act
        var act = async () => await _client.GetAsync("/");

        // Assert
        await act.Should().ThrowAsync<BrokenCircuitException>();
        counter.Should().Be(2, "even so we have may expect 4 requests to be made, after second failed circuit opens and no followup requests were made");
    }
    
    [Fact]
    public async Task ShouldRetryOnTimeoutAsWell()
    {
        // Arrange
        _handledEventsAllowedBeforeBreaking = 100;
        var counter = 0;
        await InitializeServer(async context =>
        {
            counter += 1;
            await Task.Delay(TimeSpan.FromSeconds(2));
        });
        var timer = Stopwatch.StartNew();

        // Act
        var act = async () => await _client.GetAsync("/");

        // Assert
        await act.Should().ThrowAsync<TimeoutRejectedException>("all attempts failed because of timeout");
        counter.Should().Be(4, "1 is our initial request, then 3 retry attempts");
        Math.Round(timer.Elapsed.TotalSeconds).Should().Be(4, "we made 4 request, each has 2sec delay, so we may expect 8sec in total, but because of 1sec timeout policy we are not waiting for all that time and failing fast");
    }

    [Fact]
    public async Task ShouldOpenCircuitAfterConfiguredAmountOfTime()
    {
        // Arrange
        var counter = 0;
        await InitializeServer(context =>
        {
            counter += 1;
            if (counter < 3)
            {
                context.Response.StatusCode = 500;    
            }
            return Task.CompletedTask;
        });

        // Act
        var act = async () => await _client.GetAsync("/");

        // Assert
        await act.Should().ThrowAsync<BrokenCircuitException>();
        counter.Should().Be(2, "after second failed request circuit opens - no more requests send to backend");

        await Task.Delay(TimeSpan.FromSeconds(5));
        
        var response = await _client.GetAsync("/");
        response.Should().BeSuccessful("but after configured amount of time circuit half opens and allows for new attempts");
        counter.Should().Be(3, "we did landed to server and received successful response");
    }
    
    [Fact]
    public async Task ShouldCircuitOnTimeoutAsWell()
    {
        // Arrange
        var counter = 0;
        await InitializeServer(async context =>
        {
            counter += 1;
            await Task.Delay(TimeSpan.FromSeconds(2));
        });

        // Act
        var act = async () => await _client.GetAsync("/");

        // Assert
        await act.Should().ThrowAsync<BrokenCircuitException>("all attempts failed because of timeout but after second circuit opens");
        counter.Should().Be(2, "circuit does not allow followup requests to be send");

        await Task.Delay(TimeSpan.FromSeconds(5));
        await act.Should().ThrowAsync<BrokenCircuitException>("after 5sec circuit is half open and next request will define its state - in our case server is always failing because of timeout");
        counter.Should().Be(3, "we did only one attempt which immediately open circuit back");
    }

    private async Task InitializeServer(RequestDelegate action)
    {
        _server = new WebHostBuilder()
            .UseKestrel(o => o.Listen(IPAddress.Loopback, 0))
            .Configure(app => app.Run(action))
            .Build();

        await _server.StartAsync();

        _uri = new Uri(_server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());

        var services = new ServiceCollection();
        ConfigureServices(services);
        
        var provider = services.BuildServiceProvider();
        var factory = provider.GetRequiredService<IHttpClientFactory>();
        _client = factory.CreateClient(Name);
    }

    public Task InitializeAsync()
    {
        return Task.CompletedTask;
    }

    public Task DisposeAsync()
    {
        _server.Dispose();
        return Task.CompletedTask;
    }
}
