using System;
using System.Threading.Tasks;

using Microsoft.Extensions.Caching.Distributed;
using Microsoft.Extensions.Caching.StackExchangeRedis;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

using StackExchange.Redis;

namespace StackExchangeRedisWithFallback;

public static class DistributedCacheExtensions
{
    public static void AddStackExchangeRedisCacheWithFallback(this IServiceCollection services, Action<RedisCacheOptions> setupAction)
    {
        services.AddMemoryCache(); // will be used as fallback
        services.Configure(setupAction);
        services.AddSingleton(p => Connection(p.GetRequiredService<IOptions<RedisCacheOptions>>().Value));
        services.AddSingleton(p => (RedisCache)new ServiceCollection().AddStackExchangeRedisCache(ReuseConnection(p, setupAction)).BuildServiceProvider().GetRequiredService<IDistributedCache>()); // the trick, we are instantiating Redis cache in its own service collection and adding it to our app as RedisCache instead of IDistributedCache
        services.AddSingleton<IDistributedCache, RedisDistributedCache>(); // whenever IDistributedCache is requested we will give our implementation instead of RedisCache one
        services.AddSingleton<RedisSubscriber>().AddHostedService(p => p.GetRequiredService<RedisSubscriber>()); // Subscribe to Redis notifications to invalidate local cache
    }

    /// <summary>
    /// Get connection from given options
    /// </summary>
    /// <param name="options"></param>
    /// <returns></returns>
    /// <exception cref="ArgumentNullException">Throws if no connection options awailable</exception>
    private static IConnectionMultiplexer Connection(RedisCacheOptions options)
    {
        if (options.ConnectionMultiplexerFactory != null)
        {
            return options.ConnectionMultiplexerFactory().GetAwaiter().GetResult();
        }

        if (options.ConfigurationOptions != null)
        {
            return ConnectionMultiplexer.Connect(options.ConfigurationOptions);
        }

        if (options.Configuration != null)
        {
            return ConnectionMultiplexer.Connect(options.Configuration);
        }

        throw new ArgumentNullException(nameof(options), "All connection options are null");
    }

    /// <summary>
    /// The trick to reuse existing connection in our and RedisCache implementations
    /// </summary>
    /// <param name="serviceProvider"></param>
    /// <param name="setupAction"></param>
    /// <returns></returns>
    private static Action<RedisCacheOptions> ReuseConnection(IServiceProvider serviceProvider, Action<RedisCacheOptions> setupAction) => options =>
    {
        setupAction(options);
        options.Configuration = null;
        options.ConfigurationOptions = null;
        options.ConnectionMultiplexerFactory = () => Task.FromResult(serviceProvider.GetRequiredService<IConnectionMultiplexer>());
    };
}
