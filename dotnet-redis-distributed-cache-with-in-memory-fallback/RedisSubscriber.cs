using System;
using System.Threading;
using System.Threading.Tasks;

using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

using StackExchange.Redis;

namespace StackExchangeRedisWithFallback;

public class RedisSubscriber: BackgroundService
{
    private readonly IConnectionMultiplexer _connection;
    private readonly IMemoryCache _cache;
    private readonly ILogger<RedisSubscriber> _logger;

    public RedisSubscriber(IConnectionMultiplexer connection, IMemoryCache cache, ILogger<RedisSubscriber> logger)
    {
        _connection = connection;
        _cache = cache;
        _logger = logger;
    }

    private void Handler(RedisChannel channel, RedisValue key)
    {
        if (key.IsNullOrEmpty)
        {
            return;
        }

        if (_logger.IsEnabled(LogLevel.Debug))
        {
            _logger.LogDebug("Removing '{Key}' from local cache because of '{Channel}'", key, channel);
        }

        _cache.Remove(key);
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var result = await _connection.GetDatabase().ExecuteAsync("config", "get", "notify-keyspace-events");
        if (!result.ToDictionary().TryGetValue("notify-keyspace-events", out var notifyKeyspaceEvents)|| notifyKeyspaceEvents == null || notifyKeyspaceEvents.IsNull || !Equals("AKE", notifyKeyspaceEvents.ToString()))
        {
            throw new ArgumentOutOfRangeException(nameof(notifyKeyspaceEvents), notifyKeyspaceEvents, "Redis is not configured to notify about changes, expected 'notify-keyspace-events' to be 'AKE', make sure you added '--notify-keyspace-events AKE'");
        }
        var subscriber = _connection.GetSubscriber();
        await subscriber.SubscribeAsync("__keyevent@0__:expired", Handler, CommandFlags.FireAndForget);
        await subscriber.SubscribeAsync("__keyevent@0__:del", Handler, CommandFlags.FireAndForget);
        await subscriber.SubscribeAsync("__keyevent@0__:set", Handler, CommandFlags.FireAndForget);
        if (_logger.IsEnabled(LogLevel.Debug))
        {
            _logger.LogDebug("Subscribed to notifications from Redis");
        }
    }
}
