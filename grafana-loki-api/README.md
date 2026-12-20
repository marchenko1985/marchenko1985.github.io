# Read every log entry in a Loki range query

I wanted to detect failed notebook jobs before the first support ticket. The original poller looked back five minutes but parsed only `values[0]` in each stream. A busy stream could contain many failures.

```javascript
const end = Date.now()
const url = new URL('/loki/api/v1/query_range', 'http://localhost:3100')
url.searchParams.set('query', '{app="dracula"} | json | __error__="" | isEmployer="1"')
url.searchParams.set('start', new Date(end - 300000).toISOString())
url.searchParams.set('end', new Date(end).toISOString())
const response = await fetch(url)
if (!response.ok) throw Error(String(response.status))
const { data } = await response.json()
for (const stream of data.result) {
  for (const [timestamp, line] of stream.values) {
    const event = JSON.parse(line)
    if (event.email && event.notebook && event.error && event.name)
      console.log(timestamp, 'notebook operation failed')
  }
}
```

Run as a Node.js module with fetch support. Loki returns nanosecond timestamp strings. Preserve them as strings. Account for the result limit by narrowing time windows and deduplicate overlaps before alerting. Keep user addresses, query text and raw errors out of shared messages.
