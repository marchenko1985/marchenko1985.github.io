using System.Collections.Concurrent;
using System.Diagnostics;
using Azure;
using Azure.Data.Tables; // dotnet add package Azure.Data.Tables

var token = new CancellationTokenSource();
var client = new TableClient(new Uri("https://my-awesome-app.table.core.windows.net/"), "Sample", new TableSharedKeyCredential("my-awesome-app", "xxxxxxxxxxxxxxxxx"));
var consumed = 0;
var skipped = 0;
var pushed = 0;
var batched = 0;
var deleted = 0;
var partitions = 0;
var failures = 0;
var entities = new BlockingCollection<Sample>();
var batches = new BlockingCollection<IList<Sample>>();
var filters = new[]
{
    "PartitionKey ge '0' and PartitionKey lt '5'",
    "PartitionKey ge '5'",

    // "PartitionKey ge '0' and PartitionKey lt '1' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '1' and PartitionKey lt '2' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '2' and PartitionKey lt '3' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '3' and PartitionKey lt '4' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '4' and PartitionKey lt '5' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '5' and PartitionKey lt '6' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '6' and PartitionKey lt '7' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '7' and PartitionKey lt '8' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '8' and PartitionKey lt '9' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",
    // "PartitionKey ge '9' and Timestamp lt datetime'2023-09-01T00:00:00.0000000Z'",

    // "PartitionKey ge '0' and PartitionKey lt '1'",
    // "PartitionKey ge '1' and PartitionKey lt '2'",
    // "PartitionKey ge '2' and PartitionKey lt '3'",
    // "PartitionKey ge '3' and PartitionKey lt '4'",
    // "PartitionKey ge '4' and PartitionKey lt '5'",
    // "PartitionKey ge '5' and PartitionKey lt '6'",
    // "PartitionKey ge '6' and PartitionKey lt '7'",
    // "PartitionKey ge '7' and PartitionKey lt '8'",
    // "PartitionKey ge '8' and PartitionKey lt '9'",
    // "PartitionKey ge '9'",
};


Console.Clear();
Console.CancelKeyPress += (sender, args) =>
{
    token.Cancel();
    Console.WriteLine();
    Console.WriteLine("Exiting...");
    Environment.Exit(0);
};

var readers = filters.Select(filter => Task.Run(async () =>
{
    await foreach (var entity in client.QueryAsync<Sample>(filter, 1000, ["PartitionKey", "RowKey", "Timestamp"], token.Token))
    {
        Interlocked.Increment(ref consumed);
        if (entity.Timestamp >= DateTime.UtcNow.Date.AddMonths(-3))
        {
            Interlocked.Increment(ref skipped);
            continue;
        }
        Interlocked.Increment(ref pushed);
        entities.Add(entity);
    }
}));

var grouper = Task.Run(() =>
{
    var dict = new ConcurrentDictionary<string, List<Sample>>();

    var prev = string.Empty;
    foreach (var entity in entities.GetConsumingEnumerable(token.Token))
    {
        if (prev == string.Empty)
        {
            prev = entity.PartitionKey;
        }

        dict.AddOrUpdate(entity.PartitionKey,
            key => {
                Interlocked.Increment(ref partitions);
                return [entity];
            },
            (key, list) =>
            {
                list.Add(entity);
                return list;
            });



        if (dict[entity.PartitionKey].Count >= 100 || entity.PartitionKey != prev)
        {
            if (dict.TryRemove(entity.PartitionKey, out var batch))
            {
                batches.Add(batch);
                prev = entity.PartitionKey;
                Interlocked.Increment(ref batched);
                Interlocked.Decrement(ref partitions);
            }
        }
    }

    foreach (var batch in dict.Values)
    {
        batches.Add(batch);
        Interlocked.Increment(ref batched);
        Interlocked.Decrement(ref partitions);
    }

    batches.CompleteAdding();
});

var remover = Task.Run(() => Parallel.ForEach(Partitioner.Create(batches.GetConsumingEnumerable(token.Token), EnumerablePartitionerOptions.NoBuffering), new ParallelOptions { MaxDegreeOfParallelism = Environment.ProcessorCount }, async batch =>
{
    try {
        await client.SubmitTransactionAsync(batch.Select(entity => new TableTransactionAction(TableTransactionActionType.Delete, entity)), token.Token).ConfigureAwait(false);
        Interlocked.Add(ref deleted, batch.Count);
    } catch(Exception ex) {
        Interlocked.Increment(ref failures);
    }
}));

var printer = Task.Run(() => {

    var timer = Stopwatch.StartNew();
    while(!token.IsCancellationRequested && !batches.IsCompleted)
    {
        var b = batches.IsCompleted ? "done" : "running";
        Console.SetCursorPosition(0, 0);
        Console.WriteLine(timer.Elapsed.ToString("'elapsed:       'hh':'mm':'ss"));
        Console.WriteLine($"rps:         {consumed / timer.Elapsed.TotalSeconds,10:N0}");
        Console.WriteLine($"consumed:    {consumed,10:N0}");
        Console.WriteLine($"skipped:     {skipped,10:N0}");
        Console.WriteLine($"pushed:      {pushed,10:N0}");
        Console.WriteLine($"partitions:  {partitions,10:N0}");
        Console.WriteLine($"batched:     {batched,10:N0}");
        Console.WriteLine($"deleted:     {deleted,10:N0}");
        Console.WriteLine($"failures:    {failures,10:N0}");
        Console.WriteLine($"memory:      {Process.GetCurrentProcess().WorkingSet64 / 1024 / 1024,10:N0}");
        Console.WriteLine($"batches: {b}");
        Thread.Sleep(1000);
    }

    Console.WriteLine();
    Console.WriteLine("Done");
});

await Task.WhenAll(readers);
entities.CompleteAdding();
await grouper;
await remover;
await printer;


record Sample: ITableEntity {
    public required string PartitionKey { get; set; }
    public required string RowKey { get; set; }
    public DateTimeOffset? Timestamp { get; set; }
    public ETag ETag { get; set; }
}
