# Reindex an Elasticsearch index from one primary shard to six

The `candidate-application` index had one primary shard. I rebuilt it with six and moved the application alias. My test aggregation on `statusId` took 550 ms on the old index and 20 ms on the new one. I did not control for cache warmth or shard placement, so this is a single comparison.

## Copy the documents

Save the old mappings and analysis settings and create `candidate-application-2` with those definitions and `number_of_shards: 6`. The [Reindex API](https://www.elastic.co/guide/en/elasticsearch/reference/current/docs-reindex.html) does not copy them automatically. I temporarily used zero replicas on the destination while retaining the source.

```http
POST /_reindex?slices=5&wait_for_completion=false
{
  "source": {"index": "candidate-application", "size": 10000},
  "dest": {"index": "candidate-application-2"}
}
```

I used five slices despite having one source shard. I saw a speedup on this workload. Extra slices cost memory and can produce uneven work. The batch size is per scroll, so measure both settings on the actual data.

## Check progress and switch readers

```http
GET /_tasks?detailed=true&actions=*reindex
GET /_tasks/TASK_ID
```

Use the returned task ID. In my sample the parent had no useful progress count and the five children reported 64–68% after roughly 21 minutes. For an empty destination compare `created` with `total`. Check failures and conflicts in the completed result. A million documents took 14 seconds in one test. About 16 million documents occupying 60 GB took roughly 30 minutes in another.

Reindex reads a snapshot. Pause writes for the copy or reconcile changes, including deletions, before switching. Refresh the destination, compare `_count` values and run representative queries. Restore the intended replica count and wait for allocation.

```http
POST /_aliases
{
  "actions": [
    {"remove":{"index":"candidate-application","alias":"candidate-application-alias"}},
    {"add":{"index":"candidate-application-2","alias":"candidate-application-alias"}}
  ]
}
```

Check `GET /_alias/candidate-application-alias`. The original commands mixed two destination names. Verify that the alias points to the index just validated and that the application actually uses it.
