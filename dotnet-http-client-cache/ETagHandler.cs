using System.Net;

using HttpCache.Extensions;

using Microsoft.Extensions.Caching.Distributed;
using Microsoft.Net.Http.Headers;

namespace HttpCache;

public class EntityTagDelegatingHandler: DelegatingHandler
{
    private readonly IDistributedCache _distributedCache;

    public EntityTagDelegatingHandler(IDistributedCache distributedCache)
    {
        _distributedCache = distributedCache;
    }

    public EntityTagDelegatingHandler(HttpMessageHandler innerHandler, IDistributedCache distributedCache) : base(innerHandler)
    {
        _distributedCache = distributedCache;
    }

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var cached = await _distributedCache.GetAsync(request, cancellationToken);

        if (cached?.Headers.ETag != null)
        {
            request.Headers.Add(HeaderNames.IfNoneMatch, cached.Headers.ETag.ToString());
        }

        var response = await base.SendAsync(request, cancellationToken);

        if (cached != null && response.StatusCode == HttpStatusCode.NotModified)
        {
            return cached;
        }

        if (response.Headers.ETag != null)
        {
            response.Headers.Add(HeaderNames.CacheControl, new CacheControlHeaderValue { MaxAge = TimeSpan.MaxValue }.ToString());
            await _distributedCache.SetAsync(response, cancellationToken);
        }

        return response;
    }
}
