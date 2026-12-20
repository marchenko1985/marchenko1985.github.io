# Stream search results as newline-delimited JSON

Searching every repository in an organization took long enough that I wanted to display each hit immediately. With NDJSON, the record boundary is the newline. A network read can contain several records or just part of one multibyte character.

Here is the Express route assuming `search` is an async iterable. Node handles HTTP framing. For a high-volume stream, also respect backpressure when `write` returns false and cancel work on disconnect.

```javascript
app.get('/search', async (req, res, next) => {
  res.type('application/x-ndjson')
  try {
    for await (const hit of search(req.query.term)) {
      res.write(JSON.stringify(hit) + '\n')
    }
    res.end()
  } catch (error) {
    next(error)
  }
})
```

In the browser, decode UTF-8 incrementally and keep the incomplete suffix until the next read.

```javascript
async function consume(response, show) {
  if (!response.ok || !response.body) throw Error(String(response.status))
  const reader = response.body.pipeThrough(new TextDecoderStream()).getReader()
  let pending = ''
  try {
    while (true) {
      const { value, done } = await reader.read()
      if (done) break
      const lines = (pending + value).split('\n')
      pending = lines.pop()
      for (const line of lines) if (line.trim()) show(JSON.parse(line))
    }
    if (pending.trim()) show(JSON.parse(pending))
  } finally {
    await reader.cancel()
  }
}
```

Check with `curl -N` at the service and again through the proxy to spot buffering. The old demo used `text/event-stream` to influence Chrome buffering. Actual server-sent events require their own framing.

![Search results arriving while the query is still running](demo.gif)
