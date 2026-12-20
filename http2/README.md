# Count TCP connections for concurrent HTTP/1.1 and HTTP/2 requests

I counted TCP connections at the Go server while a browser loaded a page and fetched several `/echo/` URLs in parallel. Logging inside a request handler would count requests instead. The useful event is `http.StateNew`.

```go
server.ConnState = func(conn net.Conn, state http.ConnState) {
    if state == http.StateNew {
        log.Println("GOT NEW TCP CONNECTION", conn.RemoteAddr())
    }
}
```

Configure this before starting the server. Use one origin, disable the browser cache and start each test with a fresh connection pool. In the first run I used plain HTTP and in the second I served HTTPS with HTTP/2 negotiated through ALPN. Check the protocol column in the network panel.

| Browser run | New TCP connections |
| --- | ---: |
| HTTP/1.1 | 6 |
| HTTP/2 | 1 |

HTTP/1.1 can reuse persistent connections, but the browser opened several for concurrent requests. HTTP/2 multiplexed streams over one connection. Six was the observed browser limit in this test. Server stream limits, additional origins and existing connections can change the counts.

![Browser request waterfall for HTTP/1.1](image-20230201-114626.png)

![Browser request waterfall for HTTP/2](image-20230201-114832.png)

I used localhost.direct in the original lab. Today I would use a locally trusted development certificate. Browser HTTP/2 generally needs TLS. The protocol also defines cleartext operation. The separate experiment pushing a stylesheet and image with Go’s `http.Pusher` is historical. Browser support for server push has declined.

See [header compression and reverse proxies](../http2-compression-sockets-proxy/README.md) for why a browser connection count cannot tell us what happened upstream.
