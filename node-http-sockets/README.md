# How many sockets does a Node HTTP client open for 15 requests?

I was sizing the connection pool for a service that rendered emails. My first test allowed five sockets and sent three requests. Even if all three overlapped, that test could never show what happened when the pool filled up.

I also wrote down that 50 requests per second at 20 ms each meant 50 requests in flight. I had mixed up rate and concurrency. In steady state, 50 requests/second × 0.020 seconds per request gives **one request in progress on average**. That assumes 20 ms covers the whole interval being measured. If it only measures rendering, it leaves out network time and waiting in the client queue. Bursts can still occupy several sockets.

## Count connections and concurrent requests separately

The original experiment used a Go listener to count accepted connections. This reconstruction runs both sides locally. Save it as pool.mjs and run `node pool.mjs`. Each batch starts with a fresh agent and sends all 15 requests to one HTTP/1.1 origin.

```javascript
import http from 'node:http'
import { once } from 'node:events'

let active = 0, peak = 0, connections = 0
const server = http.createServer((req, res) => {
  peak = Math.max(peak, ++active)
  setTimeout(() => {
    active--
    res.end('ok')
  }, 20)
})
server.on('connection', () => connections++)
server.listen(0, '127.0.0.1')
await once(server, 'listening')
const url = 'http://127.0.0.1:' + server.address().port

for (const maxSockets of [1, 5]) {
  connections = peak = 0
  const agent = new http.Agent({ keepAlive: true, maxSockets })
  const get = () => new Promise((resolve, reject) => {
    http.get(url, { agent }, res => {
      res.on('error', reject).on('end', resolve)
      res.resume()
    }).on('error', reject)
  })
  try {
    await Promise.all(Array.from({ length: 15 }, get))
    console.log({ maxSockets, connections, peak })
  } finally {
    agent.destroy()
  }
}
server.close()
```

On Node 24.22.3 I got the following counts.

| maxSockets | TCP connections accepted | Peak simultaneous handlers |
| --- | --- | --- |
| 1 | 1 | 1 |
| 5 | 5 | 5 |

With one socket all 15 responses came back over the same connection. With five sockets the remaining requests waited in the agent until a socket became available. The server kept each handler busy for roughly 20 ms. Consuming the body with `res.resume()` matters even when the caller only wants the status. Otherwise the response can hold up reuse.

Share the agent across calls. Creating a new agent per request gives each call its own pool. The [maxSockets limit](https://nodejs.org/api/http.html#agentmaxsockets) applies per origin within that agent. To size a real pool, measure queue time during bursts alongside upstream latency.
