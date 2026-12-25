# Restore one Elastic Cloud snapshot index under a development name

The destination needed access to the same snapshot storage. The repository settings contained a client name local to the production deployment. Copying them verbatim produced `Unknown client name`. Use the destination’s configured client and register the shared repository as read-only so only the source writes to it.

```http
GET /_snapshot/found-snapshots

GET /_cat/snapshots/production?v

POST /_snapshot/production/snapshot-name/_restore
{
  "indices": "example",
  "include_global_state": false,
  "include_aliases": false,
  "rename_pattern": "^example$",
  "rename_replacement": "restored-example",
  "index_settings": { "index.number_of_replicas": 0 }
}

GET /restored-example/_recovery?active_only=true
GET /restored-example/_count
```

Run the first request on the source and the others on the destination after registering `production`. Check version compatibility and use an authorized sanitized snapshot. The zero-replica setting was for a single-node development cluster.

A new name avoids overwriting a live index. Restoring in place requires a closed destination with the same primary shard count. Compare counts, mappings and representative searches before switching aliases. Check the [restore documentation](https://www.elastic.co/guide/en/elasticsearch/reference/7.17/snapshots-restore-snapshot.html) for the original version.

## Test the backup on an empty cluster

An earlier S3 experiment from April 2020 used two disposable single-node clusters in succession. It answered a question that's easy to miss when testing a restore on the original machine. Can I find and read the snapshot after losing the local cluster and its repository registration?

The original test indexed two documents in `articles`. Here's a reduced replay using the repository name `s3`. On the source, refresh the index and create a snapshot in an already configured writable repository.

```http
POST /articles/_refresh

PUT /_snapshot/s3/snapshot_1?wait_for_completion=true
{
  "indices": "articles",
  "include_global_state": false
}
```

Check for `SUCCESS` and zero failed shards. On a fresh compatible cluster with an empty data directory, configure its own storage credentials and register the same bucket and base path read-only. Keep the source intact during the test.

```http
GET /_snapshot/s3/snapshot_1

POST /_snapshot/s3/snapshot_1/_restore?wait_for_completion=true
{
  "indices": "articles",
  "include_global_state": false,
  "include_aliases": false
}

GET /articles/_mget
{
  "ids": ["1", "2"]
}
```

If the snapshot is missing, check the repository path and read permissions before debugging index recovery. If it is visible, check the restore response for failed shards and compare both returned documents with the originals. Listing a snapshot only tests the first half of recovery.
