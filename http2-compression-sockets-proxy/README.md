# Measure HTTP/2 header compression and check both sides of Nginx

I held the response body at 12 bytes and sent requests with large headers to Nginx. The protocol changed, but I kept the application payload the same. Here are the Nginx byte counters for each pair.

| Run | HTTP/1.1 received / sent | HTTP/2 received / sent |
| --- | --- | --- |
| First | 754 / 1,510 | 506 / 1,048 |
| Second | 1,010 / 1,510 | 701 / 1,047 |

![HTTP/1.1 request details](http.png)

![HTTP/2 request details](http2.png)

HPACK encodes HTTP/2 header fields and can reuse entries on the same connection. The counters include protocol overhead, so the differences are approximate. Curl’s `size_header` can describe decoded headers and was a poor proxy for bytes on the wire. [Body compression](../../../2022/10/http-compression/README.md) is negotiated independently.

## Check the upstream separately

The browser showed HTTP/2 while the Go handler behind the 2023 Nginx `proxy_pass` setup still saw HTTP/1.x. Logging `r.Proto` on the backend made that visible. I replaced Go with an HTTP/2-only Node.js `createSecureServer` and saw this diagnostic.

```text
Missing ALPN Protocol, expected `h2` to be available.
If this is a HTTP request: The server was not configured with the `allowHTTP1` option or a listener for the `unknownProtocol` event.
```

A direct HTTP/2 connection worked. TLS on the upstream URL did not guarantee that the proxy negotiated `h2`. Check the installed proxy version and upstream protocol settings. Enable `allowHTTP1` on Node only if HTTP/1.x is an intended fallback. For gRPC verify support along the whole path.

[Related socket experiment](../http2/README.md)
