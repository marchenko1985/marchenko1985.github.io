# Which Kafka topics have gone quiet?

I wanted a list I could take to the people who owned the producers. A cluster full of topics with zero consumer lag looked healthy, but a producer that stopped writing months ago could give me exactly the same graph.

The first pass in the cleanup scripts was this PromQL query against Kafka exporter.

```promql
max(increase(kafka_topic_partition_current_offset[1w])) by (topic) == 0
```

The order matters. Calculate movement separately for each partition, then take the largest movement for the topic. Suppose partition 0 stays at offset 50,000 while partition 1 goes from 4 to 12. Taking the maximum offset first hides all eight increments. Taking the maximum afterwards keeps the topic off the quiet list.

There are two assumptions I'd check before using that report again.

* The exporter exposes the current offset as a gauge. Prometheus treats decreases as counter resets in `increase`. For the question "did any observed offset change?" I'd use `changes`, so a truncation also sends the topic for investigation.
* The original query assumed a single cluster. Keep a cluster label if several clusters feed the same Prometheus. Substitute the label your exporter actually uses.

```promql
max by (cluster, topic) (
  changes(kafka_topic_partition_current_offset[1w])
) == 0
```

A missing partition contributes nothing. Even one sample can look perfectly flat. Compare the partitions with the broker inventory and inspect `count_over_time(kafka_topic_partition_current_offset[1w])` for gaps. At a one-minute interval I expect roughly 10,080 samples per continuously scraped series.

I joined the resulting names to owners. For each candidate I'd ask when the next write is expected and who still reads the retained data. A monthly job, a compacted lookup table and an abandoned producer can all look identical for a week. I also separate Streams changelog and repartition topics before sending the list around.

## What happens to the schemas?

The second part of the experiment was moving to a self-hosted Confluent Schema Registry. That made an easy cleanup mistake concrete. A consumer replaying yesterday's events may need a schema version that no producer uses today.

In the classic Confluent wire format the first byte is the magic byte and the next four bytes hold the schema ID in big-endian order. If an old record starts with `00 00 00 00 2A`, the reader asks the registry for ID 42. Re-registering the latest schema under the same subject doesn't guarantee that 42 means the same thing.

The first import hit an existing-subjects error. For a repeat run I'd start with a fresh destination, keep writers from changing the source during the copy, switch the destination to `IMPORT`, and transfer each subject's versions in order with their original IDs. Import referenced schemas before their dependants. The script checked the returned IDs, restored `READWRITE` and compared version lists.

Here's a read-only reconstruction of the check I'd run before switching a deployment. It also catches the case where version numbers match but the definitions differ.

```powershell
function Compare-Subject($source, $target, $subject) {
    $name = [uri]::EscapeDataString($subject)
    $path = "subjects/$name/versions"
    $versions = Invoke-RestMethod "$source/$path" -ErrorAction Stop
    foreach ($version in $versions) {
        $old = Invoke-RestMethod "$source/$path/$version" -ErrorAction Stop
        $new = Invoke-RestMethod "$target/$path/$version" -ErrorAction Stop
        foreach ($field in 'id', 'schemaType', 'schema', 'references') {
            $before = ConvertTo-Json -InputObject $old.$field -Depth 30 -Compress
            $after = ConvertTo-Json -InputObject $new.$field -Depth 30 -Compress
            if ($before -cne $after) {
                throw "$subject v$version differs in $field"
            }
        }
    }
}
Compare-Subject 'http://localhost:8081' 'http://localhost:8082' 'orders-value'
```

This checks source versions in one direction and is deliberately strict about serialization. Review formatting differences and omitted defaults manually. Check subject compatibility settings separately. Finally replay a retained record using the new registry with a cold client cache. That exercises the lookup the consumer actually makes. Only then would I roll out the endpoint change across repositories.
