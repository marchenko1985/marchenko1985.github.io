# Designing Azure Table keys for parallel reads

I wanted to answer two questions about device registrations. Which devices belong to a user? Which users have a given device? In a relational database I'd probably start with one association table and two indexes. In Azure Table Storage the first decision was which requests I wanted to make independently.

The experiment used Azure.Data.Tables and Azurite. It tried storing the association twice, then adding entries for platform, application and vendor. The tests also explored repeated row keys, batch failures and concurrent writers.

## Write down the reads first

| PartitionKey | RowKey | What a partition query returns |
| --- | --- | --- |
| user:7 | device:a | Devices for user 7 |
| user:7 | device:b | Another device for user 7 |
| user:9 | device:a | Devices for user 9 |
| device:a | user:7 | Users of device A |
| device:a | user:9 | Another user of device A |

These are synthetic IDs. In a real registration system I'd keep any delivery credential out of the keys. RowKey only needs to be unique within its partition. A partition query gives all devices for one user, and knowing both keys gives a point read.

If I need registrations for 200 users, I already know 200 partition keys. I can overlap the requests instead of waiting for the previous user's last page before starting the next. Here's a reconstruction of that read path with bounded concurrency.

```csharp
using Azure.Data.Tables;
using System.Collections.Concurrent;

static async Task<ConcurrentDictionary<int, string[]>> DevicesByUser(
    TableClient table, IEnumerable<int> users, CancellationToken cancellation)
{
    var results = new ConcurrentDictionary<int, string[]>();
    var options = new ParallelOptions {
        MaxDegreeOfParallelism = 8,
        CancellationToken = cancellation
    };
    await Parallel.ForEachAsync(users.Distinct(), options, async (user, ct) =>
    {
        var key = $"user:{user}";
        var devices = new List<string>();
        await foreach (var row in table.QueryAsync<TableEntity>(
            filter: TableClient.CreateQueryFilter($"PartitionKey eq {key}"),
            select: new[] { "RowKey" }, cancellationToken: ct))
        {
            devices.Add(row.RowKey);
        }
        results[user] = devices.ToArray();
    });
    return results;
}
```

Reuse the client. Each worker follows the continuation pages for its own partition. The dictionary includes empty arrays for users without devices. This layout assumes every row in a user partition represents a device. If the partition also contains metadata, restrict the row-key range or filter by prefix.

Eight is a starting point for measurement. I found no saved timing comparison. I'd run the same representative set at 1, 4, 8 and 16 concurrent requests, compare the returned pairs, then record elapsed time, tail latency, retries and throttling against the actual storage account. An emulator is useful for correctness. It can't tell me how Azure distributes the workload.

## The transaction boundary I missed

One draft built a single SubmitTransactionAsync batch for the forward and reverse entries. That crosses partition keys. An Azure Table entity group transaction is restricted to one table and one partition, with at most 100 operations and a 4 MiB payload. A failed action rolls back its transaction. Splitting the batch by key lets independent partitions progress concurrently but loses atomicity across the two directions.

For a rebuild I'd choose one authoritative direction. Write that association and a pending index update in the same partition transaction, then have a worker idempotently update the reverse row. Keep pending work discoverable and retryable. A deletion also needs a durable instruction to remove the reverse entry. If both directions must always agree immediately, reconsider the storage choice.

A broad index like platform:mobile can concentrate most writes on one key. More concurrent clients won't fix that. Sharding that index spreads the writes at the cost of querying all its shards when reading.

## Two clients editing one row

The PowerShell experiment read a row twice, saved both ETags, let the second client write with If-Match and then sent the first client's stale ETag. The expected result was HTTP 412, UpdateConditionNotSatisfied. Here's the equivalent check against an existing row with the .NET SDK.

```csharp
var first = (await table.GetEntityAsync<TableEntity>("user:7", "device:a")).Value;
var second = (await table.GetEntityAsync<TableEntity>("user:7", "device:a")).Value;
second["Label"] = "tablet";
await table.UpdateEntityAsync(second, second.ETag, TableUpdateMode.Merge);

first["Label"] = "phone";
try {
    await table.UpdateEntityAsync(first, first.ETag, TableUpdateMode.Merge);
    throw new InvalidOperationException("Expected a stale write to fail");
}
catch (Azure.RequestFailedException ex) when (ex.Status == 412) {
    // Read again and decide whether the change still makes sense.
}
```

The basic CRUD example used ETag.All. That explicitly accepts any current version, so it would defeat this test. Parallelize independent work and preserve the version check where two writers can touch the same entity.
