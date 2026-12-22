# Three Express listeners, three processes, or one port shared by workers?

I had an Express app for dynamic pages and another serving static files. Could I keep one public port and let the operating system run their JavaScript on different cores?

The April 2024 experiment had two versions. The easiest way to tell them apart is to return `process.pid` from each handler. Counting listening ports tells you very little.

## Two Express apps in one process

An Express app is a request handler. A plain Node HTTP server can choose which one receives the request. The first version did essentially this.

```javascript
import express from 'express'
import { createServer } from 'node:http'

const app = express()
app.get('/', (_, res) => res.send('Page from ' + process.pid))

const assets = express()
assets.use(express.static('public'))

createServer((req, res) => {
  const path = req.url.split('?')[0]
  const handler = /\.(js|css)$/.test(path) ? assets : app
  handler(req, res)
}).listen(3000, '127.0.0.1')
```

The original also called app.listen on 3001 and assets.listen on 3002 so I could hit them directly. All three listeners still ran in the same process. Calling `assets(req, res)` is a function call. It never connects to port 3002.

## Give each worker a different job

The next version used Node's built-in cluster module. The primary forked three workers and passed each a role through its environment. Each worker ran the same entry file and selected its branch at startup.

The saved proxy called an undefined is_bot function. For this reconstruction I used the extension rule from the first version and added a diagnostic endpoint for the static worker. Save as roles.mjs and run with Node after installing `npm install express@4 http-proxy@1.18.1`.

```javascript
import cluster from 'node:cluster'
import { createServer } from 'node:http'
import express from 'express'
import proxy from 'http-proxy'

const host = '127.0.0.1'
if (cluster.isPrimary) {
  for (const role of ['app', 'assets', 'proxy']) cluster.fork({ ROLE: role })
  cluster.on('exit', worker => console.error('Exited', worker.process.pid))
} else if (process.env.ROLE === 'proxy') {
  const transport = proxy.createProxyServer()
  transport.on('error', (_, req, res) => {
    if (res.headersSent) return res.destroy()
    res.writeHead(502).end('Worker unavailable')
  })
  createServer((req, res) => {
    const path = req.url.split('?')[0]
    const port = path === '/pid.txt' || /\.(js|css)$/.test(path) ? 3002 : 3001
    res.setHeader('X-Proxy-Pid', String(process.pid))
    transport.web(req, res, { target: 'http://' + host + ':' + port })
  }).listen(3000, host)
} else {
  const app = express()
  const assets = process.env.ROLE === 'assets'
  app.get(assets ? '/pid.txt' : '/', (_, res) => {
    res.json({ role: process.env.ROLE, pid: process.pid })
  })
  if (assets) app.use(express.static('public'))
  app.listen(assets ? 3002 : 3001, host)
}
```

Run `node roles.mjs`. In another terminal compare the responses.

```bash
curl -i http://127.0.0.1:3000/
curl -i http://127.0.0.1:3000/pid.txt
```

The proxy PID stays the same. The two JSON bodies have different PIDs. Now requests cross a process boundary, so we pay for another HTTP hop. The assets worker can keep handling requests while the app worker is busy. But sending a hundred dynamic requests still gives all that JavaScript to one app worker.

## Let two workers serve the same route

Stop the first example. If the goal is to use more cores for dynamic requests, try this variation as pool.mjs. Both workers call listen with the same address and port. There's no application-level reverse proxy here.

```javascript
import cluster from 'node:cluster'
import express from 'express'

if (cluster.isPrimary) {
  cluster.fork()
  cluster.fork()
} else {
  const app = express()
  let hits = 0
  app.get('/', (_, res) => res.json({ pid: process.pid, hits: ++hits }))
  app.listen(3000, '127.0.0.1')
}
```

Run `node pool.mjs` and open several independent connections.

```bash
for i in {1..8}; do curl -s http://127.0.0.1:3000/; echo; done
```

Look for two PIDs with independent counters. The unit of distribution is a connection. Several requests on one keep-alive connection can all reach the same worker. The exact distribution depends on Node's scheduling policy and the platform.

Each process has its own heap, event loop and database pool. An in-memory session or counter in one worker is invisible to the others. A pool of ten database connections per worker can become forty connections with four workers. Plan for that before scaling.

I used two workers to make the comparison visible. For a real service I'd start with `availableParallelism()` from node:os, check container limits and measure throughput and tail latency under concurrent load. Extra workers can run independent requests in parallel. They won't divide one long synchronous calculation among cores. The demo logs worker exits without replacing them, so it also needs a supervision and shutdown plan before production use.

In a local rerun on Linux with Node 24.22.3 and Express 4.22.3, the role-based example produced three distinct worker PIDs. The shared-port example split eight fresh connections four and four, with each counter starting at one. That checks routing and process isolation. I didn't measure a speedup. The older http-proxy dependency emitted a util._extend deprecation warning during forwarding.
