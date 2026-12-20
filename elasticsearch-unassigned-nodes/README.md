# Find the disk watermark blocking Elasticsearch replica allocation

The cluster UI showed five gray squares for `resumelist4`. The shard listing showed `UNASSIGNED` for IDs 0 through 4. The `r` marker identified replicas. Ask the allocator about one specific copy.

```http
GET /_cat/shards/resumelist4?v
GET /_cluster/allocation/explain
{
  "index": "resumelist4",
  "shard": 0,
  "primary": false
}
```

The decisive line was buried at the end of the long response to a manual reroute attempt. Available disk space ruled out the node. Reducing the replica count to one and putting it back to two made no difference.

I temporarily raised the low and high watermarks to 95% and 99% **used** space. That left almost no safety margin. Check `GET /_cat/allocation?v`, restore free capacity and verify the relevant version’s flood-stage threshold before adjusting limits. Recheck allocation after disk statistics refresh.
