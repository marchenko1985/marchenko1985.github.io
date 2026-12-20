# Run asynchronous jobs in series, in parallel or with a concurrency limit

I compared three ways to double the numbers 1 through 6 with randomized delays. In the real job the timer would be a file read or HTTP request. The [original discussion](http://book.mixu.net/ch7.html) explains the callback patterns.

| Strategy | Work in flight | Result order in my implementation |
|---|---|---|
| Series | One job at a time | Input order |
| Parallel | All six start immediately | Completion order |
| Limited | Start the next job when a slot opens | Completion order |

The [JavaScript implementation](control_flow.js.txt) and [test](test.js.txt) correspond to the [CoffeeScript version](control_flow.coffee.txt) and [test](test.coffee.txt). The limited example uses two slots. Choose the limit according to the resource being used. CPU count alone says little about an external service’s capacity.

## A correction to the serial Promise version

My first launcher called `items.shift()` and stopped on any falsy item, including zero. It also never forwarded rejected promises. This version leaves the input intact and propagates errors.

```js
async function series(items, work) {
  const results = []
  for (const item of items) results.push(await work(item))
  return results
}
```

For unlimited concurrency, `Promise.all(items.map(work))` starts the jobs together and returns values in input order. That differs from pushing each result when its callback fires.
