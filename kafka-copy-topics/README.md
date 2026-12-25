# What did we copy between Kafka environments?

In April 2020 I was exploring how to give a second Kafka environment the same topics and Avro schemas as the first. One possible use was keeping a test environment aligned with production. The name I gave the PowerShell tool, KafkaCopier, makes it easy to overestimate what it did.

Start with an empty test cluster. After the script finishes, can a producer find its topic and schema? That was the aim. Can a new consumer replay yesterday's events? I found a sample consumer but no loop forwarding records between clusters.

## Recreate the topic layout

The script used the Confluent.Kafka .NET admin client from PowerShell. This is the useful part of its per-topic loop, simplified. Assume the source metadata is in `$topic` and the destination admin client is already connected.

```powershell
$spec = [Confluent.Kafka.Admin.TopicSpecification]::new()
$spec.Name = $topic.Topic
$spec.NumPartitions = $topic.Partitions.Count
$spec.ReplicationFactor = 3

$specs = [System.Collections.Generic.List[Confluent.Kafka.Admin.TopicSpecification]]::new()
$specs.Add($spec)
$destination.CreateTopicsAsync($specs).GetAwaiter().GetResult()
```

Three was hardcoded. A single-broker development cluster needs one instead. The code preserved partition counts but didn't reproduce per-topic settings. If the source topic relies on compaction, compare `cleanup.policy` before testing a consumer that rebuilds state.

The original script offered to delete the destination topics and subjects first. I'd use a disposable destination and an explicit list of topics. The companion comparison script used `Compare-Object` on names. That's a useful first check, but even two identically named topics can have different partition counts.

## What happens to schema history?

The copier put the destination Schema Registry into IMPORT mode, fetched the latest version of each subject, removed the subject name from the response body and posted the remaining fields to the corresponding destination subject. It then switched the registry back to READWRITE. Here is the read-only part adapted to inspect a single subject.

```powershell
$subject = [Uri]::EscapeDataString("demo3-value")
$base = "$registry/subjects/$subject/versions"
Invoke-RestMethod $base -Headers $headers
$latest = Invoke-RestMethod "$base/latest" -Headers $headers
$latest | Select-Object id, version, schema
```

The reproduction notes showed versions `[1, 2, 3]` for one subject and `[1]` for another. Fetching only `latest` sends one schema for each. Even if the destination accepts version 3 with its original ID, that request never sends versions 1 and 2.

This matters if somebody later copies raw Confluent Avro records. A record carries the writer's schema ID. The subject's version number is a different identifier. An older record may need a schema the destination never received.

I'd test this with two synthetic records, one written against the oldest schema and one against the newest. Look up each writer ID through `GET /schemas/ids/{id}` in both registries and compare the schemas, then deserialize both records against the destination. A successful write with the latest schema alone can't answer the replay question.
