# Generate a Kibana line chart for each metric from one example

I wanted the same graph for a long list of metrics. Each chart showed the average over time, split into five lines by `host.keyword`. Only the title and the field being averaged changed.

In 2017 my script read the index pattern, parsed `_source.fields` as JSON, excluded some metadata fields by name and generated a visualization for every remaining field. A safer starting point is an explicit list of numeric fields where an average makes sense. Averaging a cumulative request counter, for example, won't give requests per second.

## Keep one example as the template

The awkward detail in the old export was that `visState` was a JSON **string** inside another JSON object. The search source was another string under `kibanaSavedObjectMeta.searchSourceJSON`. Replacing every occurrence of a field name in the exported text could change a filter as well as the plotted metric.

Here is a reconstruction for the old `_source` format. Start with one exported line chart. Keep its data source, filters and time buckets intact.

```js
function chartFor(template, field, id) {
  const chart = structuredClone(template);
  const source = chart._source;
  const state = JSON.parse(source.visState);
  const metrics = state.aggs.filter(a => a.schema === "metric");
  if (metrics.length !== 1 || metrics[0].type !== "avg") {
    throw new Error("Expected one average metric");
  }

  chart._id = id;
  source.title = field;
  state.title = field;
  metrics[0].params.field = field;
  source.visState = JSON.stringify(state);
  return chart;
}
```

For example, in Node.js with the exported object loaded as `template`, generate the array like this.

```js
const fields = ["cpu.percent", "memory.percent"];
const charts = fields.map(field => chartFor(template, field, "avg-" + field));
console.log(JSON.stringify(charts, null, 2));
```

## Check which hosts appear

In the original chart, aggregation 1 was the average, aggregation 2 grouped hosts by terms ordered by aggregation 1 descending, and aggregation 3 was an automatic date histogram on `@timestamp`. The host split came before the time buckets. Each chart could therefore show a different set of five hosts. To compare CPU and memory for the same machines, pick the hosts once and use that list in both charts.

The original generator minted random IDs on every run. The example uses stable IDs so I can compare successive outputs. For a newer Kibana installation, export a fresh example and check its references and import format first. A modern Lens visualization may have no `visState` at all.
