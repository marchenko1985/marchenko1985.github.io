# Counting job applications in near real time with Kafka

How many applications arrived in each of the last 30 minutes? How does the last hour compare with the same hour last week?

The expensive part was asking the database to go through a large volume of data again every time somebody refreshed a chart. Each application already had a natural representation as an event. If we count it when it arrives, the dashboard only needs the counts.

I tried two ways to split that work in October 2020. Both assumed one event per application. Neither sample established how to identify duplicate applications.

## Send just the timestamps to the browser

The Node.js consumer looked up the high watermark of each assigned Kafka partition and tried to start 1,000 offsets back. That gave a newly started server some history without reading the whole topic. On a topic with short retention, clamp that starting offset to the low watermark.

The server kept the latest 3,000 timestamps across all partitions. A browser fetched the initial array from `/items` and then received one timestamp per WebSocket message. Here is the core of the server, simplified from the demo.

```js
const items = [];
app.get("/items", (req, res) => res.json(items));

function onRecord({ timestamp }) {
  items.push(timestamp);
  if (items.length > 3000) items.shift();

  for (const client of wss.clients) {
    if (client.readyState === WebSocket.OPEN) {
      client.send(String(timestamp));
    }
  }
}
```

The browser discarded old timestamps, rounded the rest down to the minute and counted occurrences. Each live message incremented one point on the chart.

That was enough to watch activity, but try opening the page after a busy half hour at 200 applications per minute. The server can show at most 15 minutes of that history. Immediately after a restart with one partition, the initial replay might cover only five minutes. During a quiet spell the opposite happens. The original live chart kept 30 populated buckets, so old points could stay on screen long after they should have expired.

For a small demo I'd keep the same transport and redraw on a timer. Here's a replacement for the browser's bucketing logic. It includes the current partial minute and fills the gaps with zeroes, assuming the input history is complete.

```js
function chartPoints(timestamps, now = Date.now()) {
  const minute = 60_000;
  const start = Math.floor(now / minute) * minute - 29 * minute;
  const points = Array.from({ length: 30 }, (_, i) => ({
    x: start + i * minute, y: 0
  }));

  for (const ts of timestamps) {
    const i = Math.floor((ts - start) / minute);
    if (i >= 0 && i < points.length && ts <= now) points[i].y++;
  }
  return points;
}
```

There's also a gap between fetching the snapshot and listening for updates. A timestamp alone can't tell us whether two messages describe the same event. For a reliable handoff, subscribe first, buffer updates and include the last processed offset per partition in the snapshot. Apply only buffered records beyond those offsets. Rebuild the snapshot on reconnect.

## Let ksqlDB keep the counts

The simplest query in the experiment grouped records by the minute of their Kafka timestamp.

```sql
SELECT TIMESTAMPTOSTRING(ROWTIME, 'yyyy-MM-dd HH:mm:00') AS min,
       COUNT(*) AS cnt
FROM ApplyEventStream
GROUP BY TIMESTAMPTOSTRING(ROWTIME, 'yyyy-MM-dd HH:mm:00')
EMIT CHANGES;
```

If the count for 10:03 changes from 41 to 42, replace the value for 10:03. Adding both results would show 83. Sending these updates through a dedicated topic also lets one aggregation serve many browsers.

I also tried adding this clause before the same `GROUP BY`.

```sql
WINDOW HOPPING (SIZE 3600 SECONDS, ADVANCE BY 10 SECONDS)
```

That ten-second step is easy to misread as a dashboard refresh interval. It defines when overlapping windows start. One event can belong to 360 hourly windows, and the minute key subdivides each window again. Summing those results would count the same application many times.

Another attempt filtered incoming records against `UNIX_TIMESTAMP()` for the last hour and for the equivalent interval seven days earlier. A record that passes the filter stays in the aggregate as time advances. And starting a fresh query at the latest offset won't give it last week's events.

## What I'd rebuild

Keep one count per UTC minute, retain at least a week plus an hour of buckets and select the two ranges when reading. For a chart ending at 14:37 UTC, compare 13:37 through 14:36 today with the same 60 complete minutes seven days ago. Show the live partial minute separately. If an event arrives late, update the affected bucket.

That leaves the database out of the refresh loop and makes the work per comparison predictable. The experiment didn't record a throughput benchmark. The useful distinction was between how often events arrive, how much history we need and how often the screen should change.
