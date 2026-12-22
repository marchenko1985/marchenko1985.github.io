# Order retries, a circuit breaker and per-attempt timeouts in Polly

With `Microsoft.Extensions.Http.Polly` the first handler wraps the next one. In this setup each attempt has one second. The breaker sees individual failures, and retry sees the breaker result.

```csharp
services
  .AddHttpClient("my api client", c => c.BaseAddress = new Uri("https://example.org"))
  .AddPolicyHandler(Policy
    .Handle<TimeoutRejectedException>()
    .OrTransientHttpError()
    .WaitAndRetryAsync(new[]
    {
      // number of retries and delay between them
      TimeSpan.FromMilliseconds(100),
      TimeSpan.FromMilliseconds(500),
      TimeSpan.FromSeconds(1),
      TimeSpan.FromSeconds(2),
      TimeSpan.FromSeconds(5),
    }))
  .AddPolicyHandler(Policy
    .Handle<TimeoutRejectedException>()
    .OrTransientHttpError()
    .CircuitBreakerAsync(
      5,                       // how much consecutive failures should open circuit
      TimeSpan.FromSeconds(30) // how long circuit should be opened before trying again
    ))
  .AddPolicyHandler(Policy
    .TimeoutAsync<HttpResponseMessage>(
      TimeSpan.FromSeconds(1) // timeout for each request
    ));
```

Five delays allow six attempts. If the first five fail consecutively, the breaker opens for 30 seconds. The last retry can therefore fail immediately with `BrokenCircuitException`. This policy deliberately leaves that exception unhandled. Both outer policies handle `TimeoutRejectedException`, since the HTTP transient error helper alone misses Polly timeouts.

Putting the timeout outside retry would instead limit the entire operation. `HttpClient.Timeout` also applies across retries and has a default even when omitted. Choose one explicit overall budget and propagate cancellation. Retry only operations safe to repeat. Handle 429 separately, respecting `Retry-After` and the caller budget.

## Did the last retry reach the server?

In an earlier experiment I queued responses in a fake HTTP server. A negative delay meant fail after waiting, a positive delay meant succeed, and an empty queue meant success. The useful assertion was how many responses the client actually consumed.

Here is a smaller reconstruction using the same policy order as above. Create a console project, run `dotnet add package Polly --version 7.2.4` and replace Program.cs. I reduced the breaker threshold to two, removed retry delays and used a cancellable wait for a slow response. Each case starts with a fresh breaker.

```csharp
using Polly;
using Polly.CircuitBreaker;
using Polly.Timeout;

foreach (var script in new[] { "ok", "slow,ok", "fail,fail,ok", "fail,slow,ok" })
{
    var responses = new Queue<string>(script.Split(','));
    var retry = Policy.Handle<HttpRequestException>()
        .Or<TimeoutRejectedException>().RetryAsync(2);
    var breaker = Policy.Handle<HttpRequestException>()
        .Or<TimeoutRejectedException>().CircuitBreakerAsync(2, TimeSpan.FromSeconds(30));
    var timeout = Policy.TimeoutAsync(TimeSpan.FromMilliseconds(100));
    var pipeline = retry.WrapAsync(breaker).WrapAsync(timeout);
    int calls = 0;
    try
    {
        await pipeline.ExecuteAsync(async ct =>
        {
            calls++;
            switch (responses.Dequeue())
            {
                case "fail": throw new HttpRequestException();
                case "slow": await Task.Delay(Timeout.Infinite, ct); break;
            }
        }, CancellationToken.None);
        Console.WriteLine($"{script}: success after {calls}");
    }
    catch (BrokenCircuitException)
    {
        Console.WriteLine($"{script}: open after {calls}, next = {responses.Peek()}");
    }
}
```

I ran this on .NET 10. The last two cases left a perfectly good response in the queue.

```text
ok: success after 1
slow,ok: success after 2
fail,fail,ok: open after 2, next = ok
fail,slow,ok: open after 2, next = ok
```

In the mixed case, the breaker counted the HTTP exception and the timeout as consecutive handled failures. The second failure opened the circuit. The retry policy tried once more and the breaker threw before the delegate could take the next response. Counting only retry callbacks would overstate the number of calls.

Try removing `.Or<TimeoutRejectedException>()` from the breaker alone. The outer retry still handles timeouts, so the mixed case can now reach the third response. In a real client, reuse the breaker across calls to the same dependency so its state survives between requests.
