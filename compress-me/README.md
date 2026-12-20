# Measure ASP.NET Core response compression with curl

I served a string of repeated ASCII letters so I could predict the exact uncompressed size. This deliberately favors compression. The endpoint is for local measurements only.

```csharp
var builder = WebApplication.CreateBuilder(args);
builder.Services.AddResponseCompression(); // POI
var app = builder.Build();
app.UseResponseCompression(); // POI
app.MapGet("/kb/{kb:int}", (int kb) => new String('a', kb * 1024));
app.Run();
```

Run the app on `http://localhost:5000`. Check that `/kb/2` gives 2,048 bytes. Then compare the same 200 KiB response with and without a gzip request.

```bash
for encoding in identity gzip; do
  curl -fsS -D - -o /dev/null -H "Accept-Encoding: $encoding" \
    -w 'bytes: %{size_download} took: %{time_total}\n' http://localhost:5000/kb/200
done
```

| Request | Body bytes | Seconds in one run |
| --- | ---: | ---: |
| Plain, 2 KiB | 2,048 | 0.009286 |
| Plain, 200 KiB | 204,800 | 0.176370 |
| Gzip, 200 KiB | 935 | 0.075951 |

Check `Content-Encoding: gzip` in the response. `Transfer-Encoding: chunked` describes framing and appeared in both cases. Use `curl --compressed` to decode the body for reading. My curl 7.79.1 build returned error 61 for `br` even though the server could produce Brotli. Check `curl --version` for decoder support.

![Request path through several services](image-20221017-083543.png)

An edge proxy can compress the last hop while service-to-service calls still transfer the full body. For .NET clients, configure `HttpClientHandler.AutomaticDecompression` with the supported encodings so the client both advertises and decodes them. Compare bytes on each hop with a representative response. See the [Nginx experiment](../http-compression/README.md).
