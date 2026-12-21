# Read the last minute of a Kafka topic and exit

I wanted a little diagnostic reader that could print the partition, offset and timestamp of recent messages, then give me my terminal back. The useful part was knowing when to stop. A quiet partition can report its end while another still has thousands of messages to read.

This is the core of the C# experiment with Confluent.Kafka. Supply a topic, bootstrap servers and a cancellation token. The original used a separate admin client for metadata. Both keys and values were ignored.

```csharp
using var admin = new AdminClientBuilder(new AdminClientConfig {
    BootstrapServers = brokers
}).Build();
using var consumer = new ConsumerBuilder<Ignore, Ignore>(new ConsumerConfig {
    BootstrapServers = brokers,
    GroupId = "diagnostic-reader",
    EnableAutoCommit = false,
    EnablePartitionEof = true
}).Build();

var timeout = TimeSpan.FromSeconds(30);
var since = new Timestamp(DateTime.UtcNow.AddMinutes(-1));
var info = admin.GetMetadata(topic, timeout).Topics.Single(t => t.Topic == topic);
if (info.Error.IsError) throw new KafkaException(info.Error);

var requests = info.Partitions.Select(p => new TopicPartitionTimestamp(
    new TopicPartition(topic, new Partition(p.PartitionId)), since));
var starts = consumer.OffsetsForTimes(requests, timeout);
consumer.Assign(starts);

var finished = new HashSet<TopicPartition>();
while (finished.Count < starts.Count) {
    var record = consumer.Consume(cancellationToken);
    if (record.IsPartitionEOF) {
        finished.Add(record.TopicPartition);
        continue;
    }
    Console.WriteLine($"{record.TopicPartitionOffset} {record.Message.Timestamp.UtcDateTime:O}");
}
```

Use one UTC cutoff for every partition. The lookup finds the earliest available offset with a timestamp at or after that cutoff, or the end when there is no match. Manual assignment starts there independently of the group's committed position. Producer timestamps can arrive out of order, so filter individual records too if the time boundary matters.

The set counts distinct partitions even when one reports EOF twice. This is a catch-up test. Producers can append more records after a partition first reaches EOF, and a busy partition may never catch up. For a bounded export I'd capture each partition's exclusive high watermark first, skip ranges already empty and stop each partition at its own boundary. Keep a timeout for gaps and stalled reads.
