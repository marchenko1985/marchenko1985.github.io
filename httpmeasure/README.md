# Where did HttpClient spend those 400 milliseconds?

When an occasional request slowed down, I wanted to know what happened between starting the request and receiving the last byte. The June 2022 experiment attached an EventListener to four built-in .NET network event sources. I still have the probe but no trace identifying the cause of the original slowdown.

I reconstructed two delays locally. One server response waited 400 ms before sending headers. Another sent headers immediately and waited 400 ms before sending two bytes. A single stopwatch around the whole download made them look similar.

| Path | Headers available | Body complete |
| --- | ---: | ---: |
| /headers | 477 ms | 477 ms |
| /body | 1 ms | 402 ms |

The first request also opened the connection. The second reused it. With ResponseHeadersRead the second **RequestStop fired before the 400 ms wait**. If I had stopped measuring there I would have missed nearly all of the delay.

## Reproduce the two waits

Run this as server.py with Python 3. It listens on loopback. Keep it running in a separate terminal.

```python
from http.server import BaseHTTPRequestHandler, HTTPServer
from time import sleep

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        if self.path == "/headers":
            sleep(0.4)
        self.send_response(200)
        self.send_header("Content-Length", "2")
        self.end_headers()
        if self.path == "/body":
            sleep(0.4)
        self.wfile.write(b"ok")

HTTPServer(("127.0.0.1", 8097), Handler).serve_forever()
```

Create a console project with `dotnet new console -o probe`, replace probe/Program.cs with the following and run `dotnet run --project probe -- http://localhost:8097/headers http://localhost:8097/body`. I used SDK 10.0.405. The probe makes sequential requests through one client and logs event names without URLs, headers or payloads.

```csharp
using System.Diagnostics;
using System.Diagnostics.Tracing;

using var listener = new NetworkEvents();
using var client = new HttpClient(new SocketsHttpHandler {
    UseProxy = false, AllowAutoRedirect = false
}) { Timeout = TimeSpan.FromSeconds(10) };

foreach (var url in args)
{
    var start = Stopwatch.GetTimestamp();
    try
    {
        using var deadline = new CancellationTokenSource(TimeSpan.FromSeconds(10));
        using var response = await client.GetAsync(url, HttpCompletionOption.ResponseHeadersRead, deadline.Token);
        Console.WriteLine($"headers {(int)response.StatusCode} at {Elapsed()} ms");
        await response.Content.CopyToAsync(Stream.Null, deadline.Token);
        Console.WriteLine($"body complete at {Elapsed()} ms");
    }
    catch (HttpRequestException e) { Console.WriteLine(e.HttpRequestError); }
    catch (OperationCanceledException) { Console.WriteLine("cancelled"); }

    long Elapsed() => (long)Stopwatch.GetElapsedTime(start).TotalMilliseconds;
}

class NetworkEvents : EventListener
{
    protected override void OnEventSourceCreated(EventSource source)
    {
        if (source.Name is "System.Net.Http" or "System.Net.Sockets"
            or "System.Net.NameResolution" or "System.Net.Security")
            EnableEvents(source, EventLevel.Informational);
    }

    protected override void OnEventWritten(EventWrittenEventArgs e)
    {
        Console.WriteLine($"{e.TimeStamp:HH:mm:ss.fff} {e.EventSource.Name} {e.EventName}");
    }
}
```

The elapsed values share a start time. Subtract the headers time from the completion time to measure the remaining transfer. Passing the cancellation token to CopyToAsync matters because the HttpClient timeout stops covering the operation once GetAsync returns with ResponseHeadersRead.

## Read the gaps

These are selected lines from the first request. The timestamps are from the listener. The table uses the application stopwatch.

```text
11:21:18.250 System.Net.NameResolution ResolutionStart
11:21:18.253 System.Net.NameResolution ResolutionStop
11:21:18.255 System.Net.Sockets ConnectStart
11:21:18.258 System.Net.Sockets ConnectFailed
11:21:18.259 System.Net.Sockets ConnectStart
11:21:18.262 System.Net.Http ConnectionEstablished
11:21:18.264 System.Net.Http RequestHeadersStop
11:21:18.666 System.Net.Http ResponseHeadersStart
11:21:18.667 System.Net.Http ResponseHeadersStop
```

The failed connection looks suspicious, but a second attempt connected within milliseconds. The large gap was the 402 ms after sending the GET headers. We know the server caused it in this test. On a remote service that interval also includes transit and any intermediaries. Compare with the server trace before assigning blame.

- A slow ResolutionStart to ResolutionStop points to name resolution. Repeating a request on a pooled connection may skip DNS entirely.
- For HTTPS also look for HandshakeStart and HandshakeStop under System.Net.Security. The loopback HTTP test has no TLS handshake.
- RequestLeftQueue can include time establishing a connection. Avoid adding that duration to DNS and connect times. They can overlap.
- A fast response followed by a long body read warrants checking streaming, payload size and the receiving code. This probe discards the bytes to exclude application parsing.

The old listener also set EventCounterIntervalSec to 2. It read Increment for sum counters and Mean for averages, including DNS duration, requests started and failed, TLS handshakes and socket bytes. Keep the listener alive for several intervals if you need those trends. A short console run can finish before the first tick.

These events cover the process. In a busy service, two adjacent lines can belong to different requests. Reproduce with one request at a time first, or correlate activity IDs and application traces. Logging every event synchronously can itself change timings. Use this as a diagnostic probe.
