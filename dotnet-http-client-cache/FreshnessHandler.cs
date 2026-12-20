using HttpCache.Extensions;

using Microsoft.Extensions.Caching.Distributed;

namespace HttpCache;

public class CacheControlDelegatingHandler: DelegatingHandler
{
    private readonly IDistributedCache _distributedCache;

    public CacheControlDelegatingHandler(IDistributedCache distributedCache)
    {
        _distributedCache = distributedCache;
    }

    public CacheControlDelegatingHandler(HttpMessageHandler innerHandler, IDistributedCache distributedCache) : base(innerHandler)
    {
        _distributedCache = distributedCache;
    }

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var cached = await _distributedCache.GetAsync(request, cancellationToken);
        if (cached != null)
        {
            return cached;
        }

        var response = await base.SendAsync(request, cancellationToken);

        if (response.IsCacheable())
        {
            await _distributedCache.SetAsync(response, cancellationToken);
        }

        return response;
    }
}
