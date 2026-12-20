# Diagnose yellow Elasticsearch indices before reducing replicas

One service requested more shard copies than there were eligible nodes. Elasticsearch will not put a replica on the same node as its primary. On two eligible nodes the maximum is one replica per primary.

```powershell
$base = 'https://example.org'
$indices = Invoke-RestMethod "$base/_cat/indices?format=json&health=yellow&h=index,rep" -Headers $headers
$indices | Select-Object index, rep
Invoke-RestMethod "$base/_cluster/allocation/explain" -Headers $headers
```

Supply authenticated headers privately. A yellow index has all primaries assigned but some replicas unassigned. Check the allocation explanation for disk thresholds, tier filters or recovery first. The default explanation covers one unassigned shard. If the replica count is the cause, adjust `index.number_of_replicas` only on the affected index and correct its template for future indices. Zero replicas removes redundancy.
