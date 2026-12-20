# Azure Storage Tables mass cleanup unwanted records

Here is an use case - we have an pretty big table with bunch of unwanted records that we want to remove

The goal is to remove records older than X months

Doing thins one by one will be incredibly slow

But Azure Storage is designed in a way to handle bazillion of requests

So instead let's parallelize everything

Here is an conceptual flow

**readers**

First of all we may retriever records like so:

```cs
client.QueryAsync<TableEntity>("ParititonKey ge '0' and ParittionKey lt '1'")
```

which will receive only records where partition key starts from "0"

with this in place we may do something like:

```cs
var entities = new BlockingCollection<TableEntity>();

var filters = new [] {
  "ParititonKey ge '0' and ParittionKey lt '2'",
  "ParititonKey ge '2' and ParittionKey lt '4'",
  "ParititonKey ge '4' and ParittionKey lt '6'",
  "ParititonKey ge '8'"
};

Task.Run(() => filters.Select(filter => {
  await foreach (var entity in client.QueryAsync<TableEntity>(filter)) {
    entities.Add(entity);
  }
}))
```

as you can gues we are going to create four connections and read data in parallel, here you will notice slownes of your wifi faster than azure storage which will handle this easily

**grouper**

Even so responses have records sorted by partition key we still need to group them into batches by 100 items for further deletion

so our readers will push records to blocking collection and we will have dedicated task to process this collection, aka:

```cs
Task.Run(() =>
{
    var partitions = new ConcurrentDictionary<string, List<TableEntity>>();
    var prev = string.Empty;

    foreach (var entity in entities.GetConsumingEnumerable(token.Token))
    {
        if (prev == string.Empty)
        {
            prev = entity.PartitionKey;
        }

        partitions.AddOrUpdate(entity.PartitionKey,
            key => [entity],
            (key, list) =>
            {
                list.Add(entity);
                return list;
            });



        if (partitions[entity.PartitionKey].Count >= 100 || entity.PartitionKey != prev)
        {
            if (partitions.TryRemove(entity.PartitionKey, out var batch))
            {
                batches.Add(batch);
                prev = entity.PartitionKey;
            }
        }
    }

    foreach (var batch in partitions.Values)
    {
        batches.Add(batch);
    }

    batches.CompleteAdding();
});
```

**remover**

and finally we have our blocking collection with prepared batches for deletion which may be as easy as

```cs
Task.Run(() => Parallel.ForEach(Partitioner.Create(batches.GetConsumingEnumerable(token.Token), EnumerablePartitionerOptions.NoBuffering), new ParallelOptions { MaxDegreeOfParallelism = Environment.ProcessorCount }, async batch =>
{
    await client.SubmitTransactionAsync(batch.Select(entity => new TableTransactionAction(TableTransactionActionType.Delete, entity)), token.Token).ConfigureAwait(false);
}));
```

**printer**

just for fun we may want to collect some counters of how we are doing and print them in dedicated thread, in my case output is something like:

```log
elapsed:       00:00:49
rps:              3,281
consumed:       161,000
skipped:        160,696
pushed:             304
partitions:          58
batched:            188
deleted:            188
failures:             0
memory:             110
```

With all this in place whole table was processed in hour or two, average consumtion speed was approx ~10K documents per seconds, in a minute this scrip did deleted almost ~100K docs

The interesting fact - replacing table entity with dedicated class tripples memory usage

Whenever we need to cleanup something big our goal is just to run it somewhere with ethernet connection, as close as possible to the storage and play with number of filters

From a runner perspective - cpu and disk are not a problem, the network utilization may become a bottleneck, but still you may run multiple such scripts in different places

Here is what I have end up with

[Full example `Program.cs`](Program.cs)

Ideally bunch of code may be removed with help of custom partitioner or may be RX or even better some linq, but it was not the goal
