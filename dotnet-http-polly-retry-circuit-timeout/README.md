# dotnet polly policies for http resilient http client (retry, circuit breaker, timeout)

TLDR: http client with timeout, retry and circuit breaker

```csharp
services
  .AddHttpClient("my api client", c => c.BaseAddress = new Uri("..."))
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
      5,                       // how much subsequant failures should open circuit
      TimeSpan.FromSeconds(30) // how long circuit should be opened before trying again
    ))
  .AddPolicyHandler(Policy
    .TimeoutAsync<HttpResponseMessage>(
      TimeSpan.FromSeconds(1) // timeout for each request
    ));
```

Notes:

- DO NOT set `httpClient.Timeout` it will act as global timeout outside of polly policies
- With this setup you may receive two more additional exceptions `TimeoutRejectedException` in case of timeouts, `BrokenCircuitException` in case of opened circuit breaker
- For circuit breaker we should also add handling of `429 Too many requests`
- Package `Microsoft.Extensions.Http.Polly`

## Polly ordering and chaining of policies

In this note I want just to backup samples of tests that were used to prove polly configured the way I want

In general there are few important thigs:

- order of policies is important - they are kind of wrapping each other
- for outer policies to respect inner - their exceptions should be added as well

The best example here is combination of retry and timeout policites, aka (pseudo code):

```csharp
var retry = Polly.Retry(...);
var timeout = Polly.Timeout(...);

retry.Execute(() => doWork()); // will retry configured number of times

timeout.Execute(() => doWork()); // no retries, may timeout and throw TimeoutRejectedException


timeout.Execute( // global timeout, no matter how many retries inside
  retry.Execute( // will retry in case of failure
    () => doWork()
  )
);

retry.Execute( // will retry in case of failure
  timeout.Execute( // each attempt has its own timeout
    () => doWork()
  )
);
```

second example is about execption handling, one again pseudo code:

```csharp
var retry = Polly.Handle<DivizionByZeroException>().Retry(2);
var timeout = Polly.Timeout(5);

retry.Execute(
  timeout.Execute(
    () => 42 / zero
  )
)
```

because retry does handle `DivizionByZeroException` it will continue to retry, but, if timeout `TimeoutRejectedException` will occur nothing wont be retried and exception will bubble up

to handle such cases you may want to describe all things that may go wrong and you want to retry on:

```csharp
var retry = Polly
  .Handle<DivizionByZeroException>()
  .Or<TimeoutRejectedException>()
  .Retry(2);
var timeout = Polly.Timeout(5);

retry.Execute( // will retry on DivizionByZeroException and TimeoutRejectedException
  timeout.Execute(
    () => 42 / zero
  )
)
```

More examples may be found below

Here are tests I have ended up with:

[Full example `HttpPolly/PollyHttp.cs`](HttpPolly/PollyHttp.cs)

with them I can be sure that everything works as expected

## Retrying on non expected non JSON responses

Imagine that your backend from time to time responses with statatus code 200 OK but with content like `<h1>Cloudflare Captcha</h1>` and you want to retry them

The catch here is that this happens outside of policies we have added (they are just simple message handlers inside, and parsing response happens outside of all that policies)

Here is an example of how it might be done

[Full example `HttpPolly/HandleNonJson.cs`](HttpPolly/HandleNonJson.cs)

Here is even more examples I was played with to understand how it works

<details>
<summary>Detailed examples</summary>

[Full example `HttpPolly/PollyHttpExtensionsExperiments.cs`](HttpPolly/PollyHttpExtensionsExperiments.cs)

</details>

## Polly Cache Policy

Unfortunately it seems that we can not add Cache policy into pipeline

[Full example `HttpPolly/CacheExperiments.cs`](HttpPolly/CacheExperiments.cs)

If we will try to add it as yet another handler we wont be able to calculate cache key

But even so we can add cusome delegate handler and wrap send method into our cache policy how should we serialize and save response message

It will require some more work to be done which becomes not trivial

Also cache probably should rely on response headers

[Original dependencies and project settings](dependencies.txt)
