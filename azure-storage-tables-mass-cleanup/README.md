# Plan Azure Table Storage cleanup by partition and age

I wanted to remove records whose last modification was more than three months old. The original run read about 10,000 entities per second and removed nearly 100,000 in one minute. The table took roughly one to two hours. Those numbers describe different stages. The reader counter included rows we skipped.

## Count candidates first

```csharp
var cutoff = DateTimeOffset.UtcNow.Date.AddMonths(-3);
var before = new DateTimeOffset(cutoff, TimeSpan.Zero);
var filter = TableClient.CreateQueryFilter($"Timestamp lt {before}");
long candidates = 0;
await foreach (var row in client.QueryAsync<TableEntity>(
    filter: filter, select: new[] { "PartitionKey", "RowKey", "Timestamp" }))
{
    candidates++;
}
Console.WriteLine(candidates);
```

This uses Azure.Data.Tables and an existing TableClient. Timestamp means last modification, so use an explicit business date for creation-based retention. A timestamp filter can still scan the table.

## How the original pipeline worked

1. Split reads by disjoint **lexical** PartitionKey ranges. The notes proposed four readers. The saved version used two ranges split at `5` and assumed keys started at `0` or later. Check coverage for empty and nonnumeric keys.
2. Group records by partition. Azure Table Storage transactions support at most 100 actions within one partition and a 4 MiB payload. Flush partial groups at EOF. Parallel readers interleave keys, so seeing a different key does not prove a partition is complete.
3. Before any removal, preserve the observed ETag to avoid deleting a newer update. Reconcile failed transactions separately. The original `Parallel.ForEach` used an async delegate and could report completion before writes finished. Use an awaited worker pool with bounded queues and cancellation.
4. Track scanned, skipped, queued, confirmed and failed counts independently. I observed about three times the memory usage with a custom entity class in this test. The queue depth and unbounded buffers make that hard to attribute to the class alone.

The published example stops at counting. Run close to the storage region, plan for throttling and verify recovery from a sample before committing to a retention job.
