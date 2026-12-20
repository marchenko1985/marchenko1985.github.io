using System.Threading;
using System.Threading.Tasks;

using Microsoft.Extensions.Caching.Distributed;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Caching.StackExchangeRedis;

namespace StackExchangeRedisWithFallback;

public class RedisDistributedCache : IDistributedCache
{
    private readonly RedisCache _remote;
    private readonly IMemoryCache _local;

    public RedisDistributedCache(RedisCache remote, IMemoryCache local)
    {
        _local = local;
        _remote = remote;
    }

    public byte[]? Get(string key)
    {
        // CONSIDER: if wound in remote cache - save to local?
        return _local.Get<byte[]?>(key) ?? _remote.Get(key);
    }

    public async Task<byte[]?> GetAsync(string key, CancellationToken token = default)
    {
        // CONSIDER: if wound in remote cache - save to local?
        return _local.Get<byte[]?>(key) ?? await _remote.GetAsync(key, token);
    }

    public void Set(string key, byte[] value, DistributedCacheEntryOptions options)
    {
        _local.Set(key, value, Convert(options));
        _remote.Set(key, value, options);
    }

    public async Task SetAsync(string key, byte[] value, DistributedCacheEntryOptions options, CancellationToken token = default)
    {
        _local.Set(key, value, Convert(options));
        await _remote.SetAsync(key, value, options, token);
    }

    public void Refresh(string key)
    {
        _remote.Refresh(key);
    }

    public async Task RefreshAsync(string key, CancellationToken token = default)
    {
        await _remote.RefreshAsync(key, token);
    }

    public void Remove(string key)
    {
        _local.Remove(key);
        _remote.Remove(key);
    }

    public async Task RemoveAsync(string key, CancellationToken token = default)
    {
        _local.Remove(key);
        await _remote.RemoveAsync(key, token);
    }

    // CONSIDER: add some jitter to timespan so local cache will be 0..30 percents lower than remote
    private static MemoryCacheEntryOptions Convert(DistributedCacheEntryOptions options) => new() { AbsoluteExpiration = options.AbsoluteExpiration, AbsoluteExpirationRelativeToNow = options.AbsoluteExpirationRelativeToNow, SlidingExpiration = options.SlidingExpiration };
}
