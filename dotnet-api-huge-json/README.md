# Return per-record results for a large JSON upload in ASP.NET Core

The first two handlers in [Program.cs](Program.cs) read the entire request with `ReadToEndAsync` before constructing a JsonDocument. Even processing one array element at a time after that still requires the full payload in memory.

For `/ndjson` I sent one movie per line. The server can report a malformed record and continue parsing the next one. This example assumes the application is listening on port 5000.

```bash
curl -N -H 'Content-Type: application/x-ndjson' --data-binary @- http://localhost:5000/ndjson <<'EOF'
{"id":1,"title":"One","year":2020}
{"id":"bad","title":"Two","year":2021}
{"id":3,"title":"Three","year":2022}
EOF
```

Expect OK for 1, an error for the middle line, then OK for 3. The original log also had an unexpected success with `id: 0`. Missing integer properties deserialize to zero. The revised handler requires positive IDs and nonblank titles. It avoids echoing bad input in the response.

The HTTP status is already sent when streaming starts. Handle errors per record and detect incomplete uploads separately. Set limits on line and request sizes, respect cancellation and test buffering through the real proxy. Let Kestrel handle framing. NDJSON and server-sent events have different wire formats.

[Original dependencies](dependencies.txt) · [Reading NDJSON in a browser](../../../2022/11/chunked-ndjson/README.md)
