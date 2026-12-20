# Forward a language header through a reverse proxy in Go and .NET

Two archived proxies set `Accept-Language: en` on requests to a GraphQL server. Both originally trusted `X-Forwarded-Host` and `X-Forwarded-Proto` to choose the destination. A caller could redirect requests and their credentials elsewhere. These loopback examples pin the upstream in configuration.

## Go

```go
upstream, err := url.Parse("https://example.org")
if err != nil {
    log.Fatal(err)
}
proxy := httputil.NewSingleHostReverseProxy(upstream)
http.HandleFunc("/graphql", func(w http.ResponseWriter, r *http.Request) {
    r.Host = upstream.Host
    r.Header.Set("Accept-Language", "en")
    proxy.ServeHTTP(w, r)
})
log.Fatal(http.ListenAndServe("127.0.0.1:8080", nil))
```

## ASP.NET Core

For the equivalent route with the YARP package, register the forwarder once and reuse its HTTP handler.

```csharp
using Yarp.ReverseProxy.Forwarder;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHttpForwarder();
var app = builder.Build();
using var http = new HttpMessageInvoker(new SocketsHttpHandler {
    AllowAutoRedirect = false, UseCookies = false
});
app.MapPost("/graphql", async (HttpContext context, IHttpForwarder forwarder) =>
{
    context.Request.Headers["Accept-Language"] = "en";
    await forwarder.SendAsync(context, "https://example.org", http);
});
app.Run("http://127.0.0.1:5000");
```

Send a POST to `/graphql` and inspect the language at a test upstream you control. The Go handler also permits other methods. Decide which headers the upstream should trust before exposing either proxy. [Original dependencies before the YARP example](dependencies.txt) · [FOSDEM Go reverse proxy talk](https://www.youtube.com/watch?v=tWSmUsYLiE4)
