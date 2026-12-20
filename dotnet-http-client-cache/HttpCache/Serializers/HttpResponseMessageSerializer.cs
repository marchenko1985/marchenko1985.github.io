using System.Text;
using System.Text.Json;

using HttpCache.Converters;
using HttpCache.Models;

namespace HttpCache.Serializers;

internal static class HttpResponseMessageSerializer
{
    public static byte[] Serialize(HttpResponseMessage response)
    {
        return Encoding.UTF8.GetBytes(JsonSerializer.Serialize(HttpResponseMessageConverter.Convert(response)));
    }

    public static HttpResponseMessage? Deserialize(byte[] bytes)
    {
        var cacheable = JsonSerializer.Deserialize<CacheableHttpResponseMessage>(Encoding.UTF8.GetString(bytes));
        return cacheable == null ? null : HttpResponseMessageConverter.Convert(cacheable);
    }
}