# Diagnose yellow Elasticsearch cluster health

Yellow means all primaries are assigned but at least one replica is missing. Ask why the unassigned copy cannot be allocated.

```http
GET /_cluster/health
GET /_cat/shards?v
GET /_cluster/allocation/explain
```

My workaround toggled the replica count from zero back to one. That discards redundancy and cannot fix missing capacity. Check eligible nodes, disk watermarks and allocation filters. After correcting the constraint watch `unassigned_shards` and `initializing_shards` fall to zero. A new replica need not go through `relocating_shards`.
