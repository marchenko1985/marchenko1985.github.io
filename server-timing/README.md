# See where the server spent its time in Chrome DevTools

In May 2020 I discovered that the server could add its own measurements to the Timing tab I already used to investigate slow requests. I could see how much time a query took and how long we waited for another service, right next to the browser's network timings. All it took was one HTTP response header.

```http
Server-Timing: database;dur=125, upstream;dur=340
```

Each `dur` is in milliseconds. The server chooses the names and measures the work. The browser already knows how to display the [Server-Timing header](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Server-Timing).

## Try it with two delays

My original Express demo returned “Hello World” after two random waits. Here is a reconstruction using only Node.js built-ins and fixed delays so the two measurements are easy to recognize. Save it as `demo.mjs` and run `node demo.mjs` with Node 22 or later.

```js
import { createServer } from 'node:http'
import { setTimeout as sleep } from 'node:timers/promises'

createServer(async (req, res) => {
  if (req.url === '/') {
    res.setHeader('Content-Type', 'text/html')
    res.end(`<button>Run demo</button><output></output>
      <script>
        document.querySelector('button').onclick = async () => {
          const response = await fetch('/demo', { method: 'POST' })
          document.querySelector('output').textContent = await response.text()
        }
      </script>`)
    return
  }

  if (req.url !== '/demo' || req.method !== 'POST') {
    res.writeHead(404).end()
    return
  }

  const timings = []
  async function measure(name, work) {
    const start = performance.now()
    const result = await work()
    const ms = (performance.now() - start).toFixed(1)
    timings.push(`${name};dur=${ms}`)
    return result
  }

  await measure('firstSleep', () => sleep(125))
  await measure('secondSleep', () => sleep(340))
  res.setHeader('Server-Timing', timings.join(', '))
  res.end('Hello World')
}).listen(3000, '127.0.0.1')
```

1. Open `http://127.0.0.1:3000/` in Chrome and open **DevTools → Network**.
2. Click **Run demo**. Select the **demo** request and open **Timing**.
3. Look for **Server Timing** near the bottom. Expect roughly 125 ms for `firstSleep` and 340 ms for `secondSleep`. The raw values are also in **Headers → Response Headers**.

The detail that mattered in the original was preserving the first measurement when adding the second. Calling `setHeader` twice with the same name replaces the previous value. The Express version read the existing header and appended to it. Here I collect the values per request and set the header once, before writing the body.

## Read the numbers from the page

After clicking the button, run this in the DevTools console on the same page.

```js
const url = new URL('/demo', location.href).href
const request = performance.getEntriesByName(url, 'resource').at(-1)
console.table(request.serverTiming.map(({ name, duration }) => ({ name, duration })))
```

Replace the two sequential calls with this block and restart Node.

```js
await Promise.all([
  measure('firstSleep', () => sleep(125)),
  measure('secondSleep', () => sleep(340))
])
```

Here is what Chromium measured when I replayed the demo locally.

| Execution | firstSleep | secondSleep | Browser request duration |
| --- | ---: | ---: | ---: |
| Sequential | 125.7 ms | 340.7 ms | 468.5 ms |
| Parallel | 125.6 ms | 340.9 ms | 343.0 ms |

The individual durations barely changed. The header gives you durations without start times, so adding them up can double-count overlapping work.

Anyone who can see the response can read the header. I would use labels like `database` and `upstream` and leave query text, customer identifiers and internal hostnames out of it.
