# Send Windows Performance Monitor samples to Elasticsearch from Node.js

When a machine slowed down I wanted to see processor and memory counters on the same timeline. My little collector used the Node.js perfmon package to enumerate the available counters on Windows. It kept only processor paths containing `_Total` and collected the full memory set. That gave me a machine-wide view without a separate series for every core.

## One document per counter family per sample

Here is the loop reconstructed from the demo. It uses the historical perfmon callback API and a supplied Elasticsearch client with the newer document argument. The two subscriptions run independently.

```js
function normalize(path) {
  return path.toLowerCase().replace(/&/g, 'and').replace(/%/g, 'percent')
    .replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '')
}

function sample(counter, counters, now) {
  const time = now.toISOString()
  const document = { '@timestamp': time, counter }
  for (const [path, value] of Object.entries(counters)) {
    const key = normalize(path)
    if (!key || Object.hasOwn(document, key)) throw Error(path)
    document[key] = value
  }
  return { index: 'perfmonbeat-' + time.slice(0, 10).replace(/-/g, '.'),
           document }
}

function watch(perfmon, client, family) {
  perfmon.list(family, (err, data) => {
    if (err) throw err
    const counters = data.counters.filter(path =>
      family !== 'processor' || path.includes('_Total'))
    if (!counters.length) throw Error('No counters for ' + family)
    perfmon({ counters, sampleInterval: 5 }, async (error, data) => {
      if (error) return console.error(error)
      try {
        await client.index(sample(family, data.counters, new Date()))
      } catch (e) { console.error(e) }
    })
  })
}

watch(perfmon, client, 'processor')
watch(perfmon, client, 'memory')
```

At five-second intervals that's about 24 documents per minute per machine. Plot both families in the same time buckets. Joining on an exact timestamp can miss almost every pair. The timestamp here records when the callback ran.

## Check the field names first

A path like `\Processor(_Total)\% Processor Time` becomes `processor_total_percent_processor_time`. Turning the percent sign into a word preserves a useful distinction. But `A-B` and `A B` both become `a_b`. The original silently replaced the first measurement. The guard above makes the collision visible.

Before reusing this, print the paths on the target machine. Windows counter names can be localized. For several machines I'd add a host field and keep machine names out of dynamic field names. I'd also bound outstanding writes. An async callback alone won't slow down the sampler if Elasticsearch falls behind.
