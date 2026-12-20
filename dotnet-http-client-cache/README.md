# Test max-age and ETag caching in a .NET HTTP handler

I wanted callers to make ordinary HttpClient requests while a `DelegatingHandler` handled repeat reads. Two tests distinguish saving a round trip from saving a response body.

| Scenario | Requests received by the server | Body returned to the caller |
| --- | --- | --- |
| [max-age test](MaxAgeTests.cs), first two reads within five seconds | 1 | Cached on the second read |
| Same test after expiry | 2 total | Fresh |
| [ETag test](ETagTests.cs), two reads | 2 | Cached body on a 304 |

In the [freshness handler](FreshnessHandler.cs), a hit with remaining freshness skips `base.SendAsync`. In the [validation handler](ETagHandler.cs), send the stored ETag in `If-None-Match`. The server can return `304 Not Modified` without a body. Merge updated metadata into the stored response so the caller still reads `Hello World`.

The prototype serialized messages into `IDistributedCache`. For a local cache, store immutable body bytes and relevant metadata and create a fresh response for each caller. Otherwise disposing one response can break later reads. The [original serializer](HttpCache/Serializers/HttpResponseMessageSerializer.cs) and tests are excerpts. [Project settings](dependencies.txt)

The demo keyed GET and HEAD by method and URI alone. Keep it to public fixtures. A shared cache can leak private responses unless it handles authorization, `Vary`, `private` and `no-store`. Also account for `Age` and revalidation directives. A positive `max-age` alone is insufficient. See [HTTP caching rules](https://www.rfc-editor.org/rfc/rfc9111).
