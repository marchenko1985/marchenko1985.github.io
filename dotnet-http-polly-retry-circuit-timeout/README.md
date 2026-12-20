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
