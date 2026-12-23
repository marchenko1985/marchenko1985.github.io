# Retry a jQuery AJAX request without calling fail four times

My 2017 demo had three buttons. One returned HTTP 200, another returned 500, and the last one returned 200 after 1.5 seconds. The client timed out after one second.

I wanted the page to show an error only when the last attempt failed. The easiest way to get this wrong was to return the first `$.ajax()` call. Once its promise rejects, a successful second request can't change what the caller saw.

## Give the whole operation one promise

The old page used jQuery 3.2.1. Here is a cleaned-up version. The demo chose a random button's URL for each retry so I could watch a failure turn into success. This version keeps requesting the same URL.

```js
function getWithRetry(url) {
  const result = $.Deferred();
  const delays = [100, 1000, 5000];
  let next = 0;

  function attempt() {
    $.ajax({ url, type: "GET", timeout: 1000 })
      .done((data, status, xhr) => {
        result.resolve(data, status, xhr);
      })
      .fail((xhr, status, error) => {
        const retryable = status === "timeout" || xhr.status === 500;
        if (retryable && next < delays.length) {
          setTimeout(attempt, delays[next++]);
          return;
        }
        result.reject(xhr, status, error);
      });
  }

  attempt();
  return result.promise();
}
```

Each request has its own success and failure callbacks. The caller attaches handlers once to the outer promise.

```js
getWithRetry("/report")
  .done(data => console.log(data))
  .fail((xhr, status) => console.error(status, xhr.status))
  .always(() => $("#spinner").hide());
```

Three delays mean **four attempts**. The original code counted backwards through `[5000, 1000, 100]` using a post-decrement. Writing the delays in execution order makes the budget easier to see.

## What the timeout button demonstrated

If every response takes 1.5 seconds, every attempt misses the same one-second deadline. Waiting longer between attempts doesn't give the server longer to answer a single request. The caller can wait about 10.1 seconds for four timeouts plus 6.1 seconds of delays.

| Server behavior | GET requests | Caller sees |
|---|---:|---|
| 500, then 200 | 2 | One success |
| Slow 200, then immediate 200 | 2 | One success |
| 404 | 1 | One failure |
| Always 500 | 4 | One failure |

The slow request may still be running on the server when the retry arrives. That's why I kept the example to a read-only GET. Repeating a payment or order submission after a timeout would need a way to recognize the same operation.

Two limitations matter in a real jQuery page. The returned promise doesn't expose the active request's `abort()` method. And global `ajaxError` handlers still observe individual failures. If a global handler displays a toast, moving the local failure callback alone won't suppress those messages.
