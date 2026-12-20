# Disable replicas for a single Elasticsearch development index

A single node cannot hold a replica of its own primary shard. An unqualified `PUT _settings` can affect unrelated indexes.

```http
PUT /demo/_settings
{ "index": { "number_of_replicas": 0 } }
```

Only the primary copy remains. [Check shard allocation](../elasticsearch-replica/README.md) before changing redundancy on a multi-node cluster.
