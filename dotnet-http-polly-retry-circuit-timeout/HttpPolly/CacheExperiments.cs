using System;
using System.Collections.Generic;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

using FluentAssertions;

using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.DependencyInjection;

using Polly;
using Polly.Caching;
using Polly.Caching.Memory;
using Polly.Extensions.Http;

using Xunit;

namespace HttpPolly;

public class CacheExperiments
{
    [Fact]
    public async Task SetupSample()
    {
        // Arrange
        var counter = 0;
        using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                counter += 1;
                await context.Response.WriteAsync(DateTime.Now.ToShortTimeString());
            });
        }).Build();
        await server.StartAsync();
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());
        var http = new HttpClient();
        http.BaseAddress = uri;

        // Act
        var response = await http.GetAsync("/");

        // Assert
        response.Should().BeSuccessful();
        counter.Should().Be(1);
    }

    [Fact]
    public async Task OuterCacheSample()
    {
        // Arrange
        var counter = 0;
        using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                counter += 1;
                await context.Response.WriteAsync(context.Request.Query["name"].FirstOrDefault()?.ToUpper() ?? "ANONYMOUS");
            });
        }).Build();
        await server.StartAsync();
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());

        var services = new ServiceCollection();
        services
            .AddHttpClient("demo", c => c.BaseAddress = uri)
            .AddPolicyHandler(HttpPolicyExtensions
                .HandleTransientHttpError()
                .RetryAsync(3));
        var provider = services.BuildServiceProvider();
        var factory = provider.GetRequiredService<IHttpClientFactory>();
        var http = factory.CreateClient("demo");

        var memoryCache = new MemoryCache(new MemoryCacheOptions());
        var memoryCacheProvider = new MemoryCacheProvider(memoryCache);
        var cache = Policy.CacheAsync<string>(memoryCacheProvider, new AbsoluteTtl(DateTimeOffset.Now.Date.AddDays(1)));

        // Act & Assert
        var response = await http.GetStringAsync("/?name=Alex");
        response.Should().Be("ALEX");
        counter.Should().Be(1);

        var key = "Alex";
        response = await cache.ExecuteAsync(async context => await http.GetStringAsync($"/?name={key}"), new Context(key));
        response.Should().Be("ALEX");
        counter.Should().Be(2);

        response = await cache.ExecuteAsync(async context => await http.GetStringAsync($"/?name={key}"), new Context(key));
        response.Should().Be("ALEX");
        counter.Should().Be(2, "response from cache");
    }
    
    [Fact]
    public async Task InnerCacheSample__WontWorkBecauseWeCannotSerializeHttpResponseMessage()
    {
        // Arrange
        var counter = 0;
        using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                counter += 1;
                await context.Response.WriteAsync(context.Request.Query["name"].FirstOrDefault()?.ToUpper() ?? "ANONYMOUS");
            });
        }).Build();
        await server.StartAsync();
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());

        var memoryCache = new MemoryCache(new MemoryCacheOptions());
        var memoryCacheProvider = new MemoryCacheProvider(memoryCache);
        var cache = Policy.CacheAsync<HttpResponseMessage>(memoryCacheProvider, new AbsoluteTtl(DateTimeOffset.Now.Date.AddDays(1)));
        
        var services = new ServiceCollection();
        services.AddSingleton<AsyncCachePolicy<HttpResponseMessage>>(cache);
        services.AddSingleton<CachePolicyDelegatingHandler>();
        services
            .AddHttpClient("demo", c => c.BaseAddress = uri)
            .AddHttpMessageHandler<CachePolicyDelegatingHandler>()
            .AddPolicyHandler(HttpPolicyExtensions
                .HandleTransientHttpError()
                .RetryAsync(3));
        var provider = services.BuildServiceProvider();
        var factory = provider.GetRequiredService<IHttpClientFactory>();
        var http = factory.CreateClient("demo");


        // Act & Assert
        var response = await http.GetStringAsync("/?name=Alex");
        response.Should().Be("ALEX");
        counter.Should().Be(1);
        
        response = await http.GetStringAsync("/?name=Alex");
        // response.Should().Be("ALEX");
        counter.Should().Be(1, "second request comes from cache");
        response.Should().Be("", "even so we grab HttpResponseMessage from cache it has no body anymore");

    }

    [Fact]
    public async Task HttpResponseMessageCanBeSerializedButContentWillBeEmpty()
    {
        // Arrange
        var counter = 0;
        using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                counter += 1;
                await context.Response.WriteAsync("Hello World");
            });
        }).Build();
        await server.StartAsync();
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());

        var http = new HttpClient();
        http.BaseAddress = uri;

        var httpResponseMessage = await http.GetAsync("/");
        httpResponseMessage.Should().BeSuccessful();
        counter.Should().Be(1);

        var serialized = JsonSerializer.Serialize(httpResponseMessage);
        serialized.Should().NotBeEmpty();
        serialized.Should().Contain("\"Content\":{\"Headers\":[]}", "content is not serialized");

        var response = await httpResponseMessage.Content.ReadAsStringAsync();
        response.Should().Be("Hello World");
        
        serialized = JsonSerializer.Serialize(httpResponseMessage);
        serialized.Should().NotBeEmpty();
        serialized.Should().Contain("\"Content\":{\"Headers\":[]}", "even after we read response");

        var act = () => JsonSerializer.Deserialize<HttpResponseMessage>(serialized);
        act.Should().Throw<NotSupportedException>("even worse we can not deserialize because of content");

        httpResponseMessage.Content = null;
        var withoutContent = JsonSerializer.Serialize(httpResponseMessage);
        withoutContent.Should().NotBeEmpty();
        act = () => JsonSerializer.Deserialize<HttpResponseMessage>(withoutContent);
        act.Should().Throw<NotSupportedException>("even if we try to nullify content");

    }
    
    [Fact]
    public async Task HttpResponseMessageCanBeSerializedByParts()
    {
        // Arrange
        var counter = 0;
        using var server = new WebHostBuilder().UseKestrel(o => o.Listen(IPAddress.Loopback, 0)).Configure(app =>
        {
            app.Run(async context =>
            {
                counter += 1;
                await context.Response.WriteAsJsonAsync(new { message = "Hello World" });
            });
        }).Build();
        await server.StartAsync();
        var uri = new Uri(server.ServerFeatures.Get<IServerAddressesFeature>()!.Addresses.First());

        var httpClient = new HttpClient();
        httpClient.BaseAddress = uri;

        var httpResponseMessage = await httpClient.GetAsync("/");
        httpResponseMessage.Should().BeSuccessful();
        counter.Should().Be(1);

        var bytes = await httpResponseMessage.Content.ReadAsByteArrayAsync();
        bytes.Should().NotBeEmpty("we may read response as bytes");
        var contentType = httpResponseMessage.Content.Headers.ContentType;
        contentType.Should().NotBeNull("and header(s)");

        var cacheable = new CacheableHttpResponseMessage
        {
            Headers = httpResponseMessage.Headers,
            Version = httpResponseMessage.Version,
            ReasonPhrase = httpResponseMessage.ReasonPhrase,
            StatusCode = httpResponseMessage.StatusCode,
            Bytes = bytes,
            ContentType = contentType
        };
        var serialized = JsonSerializer.Serialize(cacheable);
        serialized.Should().NotBeEmpty("we may serialize it now");
        var deserialized = JsonSerializer.Deserialize<CacheableHttpResponseMessage>(serialized);
        deserialized.Should().NotBeNull();

        var restored = new HttpResponseMessage();
        foreach (var header in deserialized!.Headers)
        {
            restored.Headers.Add(header.Key, header.Value);
        }
        restored.Version = deserialized!.Version;
        restored.ReasonPhrase = deserialized!.ReasonPhrase;
        restored.StatusCode = deserialized.StatusCode;
        restored.Content = new ByteArrayContent(deserialized!.Bytes);
        restored.Content.Headers.ContentType = deserialized!.ContentType;

        var str = await restored.Content.ReadAsStringAsync();
        str.Should().Contain("{\"message\":\"Hello World\"}");
    }
}

public class CachePolicyDelegatingHandler : DelegatingHandler
{
    private readonly AsyncCachePolicy<HttpResponseMessage> _cache;

    public CachePolicyDelegatingHandler(AsyncCachePolicy<HttpResponseMessage> cache)
    {
        _cache = cache;
    }

    public CachePolicyDelegatingHandler(HttpMessageHandler innerHandler, AsyncCachePolicy<HttpResponseMessage> cache) : base(innerHandler)
    {
        _cache = cache;
    }

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        return await _cache.ExecuteAsync(
            async (ctx, ct) => await base.SendAsync(request, ct), 
            new Context(request.RequestUri?.ToString()), // FIXME: should be more preciese
            cancellationToken
        );
        //return base.SendAsync(request, cancellationToken);
    }
}

public class CacheableHttpResponseMessage
{
    public HttpStatusCode StatusCode { get; set; }
    public IEnumerable<KeyValuePair<string, IEnumerable<string>>> Headers { get; set; }
    public Version Version { get; set; }
    public string? ReasonPhrase { get; set; }

    public byte[] Bytes { get; set; }
    public MediaTypeHeaderValue? ContentType { get; set; }
}
