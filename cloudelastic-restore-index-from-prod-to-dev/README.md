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
