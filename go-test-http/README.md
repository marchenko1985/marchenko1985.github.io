# Test both sides of a Go HTTP call with httptest and RoundTripper

I tried four tests against the same two boundaries. The HTTP client reads a cat fact from JSON. The server writes `Hello World` followed by a newline.

| Target | With a loopback socket | Without a socket |
| --- | --- | --- |
| [Client](client/main.go) | Give the repository `httptest.NewServer`’s URL | Inject an `http.Client` with a fake `RoundTripper` |
| [Handler](server/main.go) | Start a test server wrapping the handler | Call the handler with `httptest.NewRequest` and `NewRecorder` |

In the [client tests](client/main_test.go), the fake returns an `http.Response` with a readable body. This exercises decoding and is convenient for transport errors. Use the test server when the actual method, path, headers or encoding matter. A 404 is an HTTP response, so check the status separately from the Go error.

The [handler tests](server/main_test.go) compare the response body including the trailing newline. A recorder calls the handler directly and skips routing middleware unless you pass the mux instead. Keep the pairs in separate directories because both use package main.

```bash
go test client/main.go client/main_test.go
go test server/main.go server/main_test.go
```

[Original dependencies](dependencies.txt) · [Client tutorial](https://www.youtube.com/watch?v=ebEfF1wzc54) · [Server tutorial](https://www.youtube.com/watch?v=tCAl8fdqDnM)
