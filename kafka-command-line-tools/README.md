# Test Kafka message formats and replay files with the console tools and Connect

I needed to replay known events, generate larger datasets and check exactly what consumers could read. The most useful distinction was where validation happened. A console producer could accept a line that failed at the consumer, while an Avro producer could reject it before publishing.

These experiments used the Confluent 5.3.x tools. My local broker advertised `localhost:9092`. Run the commands from a shell where that address reaches the broker. Older console producers used `--broker-list` in place of `--bootstrap-server`.

## Separate the key from the value

Use a disposable topic. Replication factor one was for a single local broker.

```bash
kafka-topics --bootstrap-server localhost:9092 --list
kafka-topics --bootstrap-server localhost:9092 --create --topic demo2 \
  --partitions 3 --replication-factor 1
kafka-console-producer --bootstrap-server localhost:9092 --topic demo2 \
  --property parse.key=true --property 'key.separator=|'
```

Type one record per line. An explicit separator keeps colons inside JSON intact.

```text
1|{"foo":"bar"}
2|{"acme":42}
```

In another terminal read both parts.

```bash
kafka-console-consumer --bootstrap-server localhost:9092 --topic demo2 \
  --from-beginning --property print.key=true --property 'key.separator=|'
```

The two keys may land in different partitions. Ordering is per partition. For unkeyed messages omit both producer properties. With parsing enabled a line missing the separator produced `No key found on line 3: acme`.

| Input | What I learned |
| --- | --- |
| `1:one` with a colon separator | The old console line reader produced text bytes for `1`. An integer deserializer expects a four-byte integer. |
| A JSON value or JSON key | Text tools can display it unchanged. Only a JSON-aware reader checks its syntax. |
| `foo` sent to a JSON reader | The consumer failed with `Unrecognized token 'foo'`. Skipping messages on error hides gaps in a replay. |

## Avro and Schema Registry

I used the Avro console tools from `confluentinc/cp-schema-registry:5.3.2` and a separate topic. With the registry reachable on port 8081, the producer converts each JSON line to the declared Avro record.

```bash
kafka-avro-console-producer --broker-list localhost:9092 --topic AvroDemo \
  --property schema.registry.url=http://localhost:8081 \
  --property value.schema='{"type":"record","name":"Demo","fields":[{"name":"foo","type":"string"}]}'
```

`{"foo":"bar"}` fits. `{"acme":42}` produced `Expected field name not found: foo`. Read with `kafka-avro-console-consumer` using the same registry and `--from-beginning`.

My integer key attempt failed with `Expected record-start. Got VALUE_NUMBER_INT`. The error included the entire line `1|{"foo":"hello"}` as the value. Check `parse.key` and the separator before investigating the integer schema. For an Avro key supply its own `key.schema` as well. A raw string key and an Avro-encoded string have different wire formats.

To replay a host file into a container use `docker exec -i kafka <command> < source.txt`. If the file lives inside the container, use a shell there to perform the redirection.

### Generate a C# record from a registered value schema

In a later PowerShell experiment I wanted the consumer's C# class to come from the same schema the producer registered. I used Apache.Avro 1.10.0 from NuGet and loaded `lib/netstandard2.1/Avro.dll` from the extracted package.

My original script sampled the first four subjects **before** filtering them. That can skip every useful subject. Here is a reconstruction for a local registry containing a few independent Avro records using the default topic-based subject names.

```powershell
$ErrorActionPreference = 'Stop'
Add-Type -Path ./lib/netstandard2.1/Avro.dll
$registry = 'http://127.0.0.1:8081'
$generator = [Avro.CodeGen]::new()
$subjects = Invoke-RestMethod "$registry/subjects"

foreach ($name in $subjects) {
    if ($name -like '_confluent-*' -or $name -notlike '*-value') { continue }
    $subject = [uri]::EscapeDataString($name)
    $version = Invoke-RestMethod "$registry/subjects/$subject/versions/latest"
    if ($version.schemaType -and $version.schemaType -ne 'AVRO') { continue }
    if ($version.references) { throw "Resolve references for $name first" }
    Write-Host "$name version $($version.version)"
    $generator.AddSchema([string]$version.schema)
}

$generator.NamespaceMapping['Sample'] = 'Example.Events'
$null = $generator.GenerateCode()
$generator.WriteTypes((Join-Path $PWD 'generated'))
```

The original called `/versions/latest/schema`, which returns the schema itself. The version endpoint above wraps the schema in a JSON response. Its `schema` property is already the string that `AddSchema` needs. That also gives me the version number to log.

For a test I used the earlier Demo record with an explicit namespace.

```json
{"type":"record","name":"Demo","namespace":"Sample","fields":[{"name":"foo","type":"string"}]}
```

With a mock registry returning `Demo-key`, a system subject and `Demo-value`, only the value schema was fetched. The actual Avro generator wrote `generated/Example/Events/Demo.cs` with a string property named `foo`. The namespace mapping changed the C# namespace. The embedded Avro schema still named the record `Sample.Demo`.

For a repeatable build, pin the version in the URL and keep the schema alongside the generated code. A registry containing references needs a resolution step before generation. The script deliberately stops on those records.

## Replay a file with Kafka Connect

A source writes to Kafka and a sink reads from it. In standalone mode I used `connect-standalone worker.properties source.properties sink.properties`. The worker needs the FileStream plugin and access to both file paths. In the local worker configuration I used text converters.

```properties
bootstrap.servers=localhost:9092
key.converter=org.apache.kafka.connect.storage.StringConverter
value.converter=org.apache.kafka.connect.storage.StringConverter
offset.storage.file.filename=/tmp/standalone.offsets
```

Save the source and sink as separate files.

```properties
name=demo-source
connector.class=org.apache.kafka.connect.file.FileStreamSourceConnector
tasks.max=1
file=/work/demo.ndjson
topic=demo-file
```

```properties
name=demo-sink
connector.class=org.apache.kafka.connect.file.FileStreamSinkConnector
tasks.max=1
file=/work/captured.ndjson
topics=demo-file
```

Append a newline-terminated record and watch the sink. Offsets survive restarts if the offset file survives. Use a fresh test directory, topic and connector names for a clean replay. A file source emits strings. `JsonConverter` can wrap a string in a schema and payload or quote it even with schemas disabled. `StringConverter` preserved my raw JSON lines. An invalid line such as `non json` still fails at a consumer expecting JSON.

## Generate traffic and move to a hosted broker

I installed the [Datagen plugin](https://github.com/confluentinc/kafka-connect-datagen) separately in the Connect 5.3.2 image. Its Avro field definitions accepted generator settings in `arg.properties`. I selected a field with `schema.keyfield` and used `AvroConverter` with the registry. With default topic naming the subjects were `AvroDatagen-key` and `AvroDatagen-value`. The message `Stopping connector: generated the configured 1000 number of messages` meant the configured limit had been reached.

For Confluent Cloud I supplied broker configuration to each client and separate Schema Registry settings to the Avro tools. The worker’s producer and consumer also needed the correct client settings. Keep credentials in private configuration files. My standalone worker stored offsets locally. Distributed workers instead share a group ID and Kafka topics for configurations, offsets and status. Keep the Connect REST endpoint private. I avoided exposing port 8083 when running more than one local worker.

## Send just one field to an HTTP endpoint

In May 2020, while we were introducing Kafka, I tried sending records to a test HTTP server without writing a consumer. The smallest Avro schema I used was a record called `demo` with one integer field, `id`. Even with one field, `{"id":42}` and `42` are different inputs to a sink.

Here is a condensed configuration combining two variants of that experiment. It assumes a Kafka Connect worker with Confluent's HTTP Sink plugin and Avro converter installed. The hostnames must resolve from the worker.

```json
{
  "name": "send-demo-id",
  "config": {
    "connector.class": "io.confluent.connect.http.HttpSinkConnector",
    "topics": "demo",
    "http.api.url": "http://echo:8080/events",
    "value.converter": "io.confluent.connect.avro.AvroConverter",
    "value.converter.schema.registry.url": "http://schema-registry:8081",
    "transforms": "ExtractField",
    "transforms.ExtractField.type": "org.apache.kafka.connect.transforms.ExtractField$Value",
    "transforms.ExtractField.field": "id"
  }
}
```

The converter decodes the Avro bytes into a Connect record. The transform picks out the field before the sink formats the HTTP request. In a replay with Kafka Connect 3.9.1 I passed a Connect struct containing `id=42` and a key of `order` through the transform. The output value was an `INT32` equal to 42 and the key stayed `order`.

That checks what the sink receives. To check the actual HTTP body, send one record to an echo server and inspect the body and headers. Then repeat without the three transform settings. A JSON-looking string is still a string, so a string converter alone won't give this transform a field to extract.

I had tried a similar operation in a custom Apache NiFi processor. It read an identifier with JSONPath, put it in a FlowFile attribute called `match` and replaced the content with the identifier. For the Kafka demo I only needed the replacement, which took three settings.

One error I saved was `ConnectException: Error while attempting to create/find topic(s) '_confluent-command'`. That was a different topic from `demo`. My single-broker lab used `confluent.topic.bootstrap.servers=broker:29092` and `confluent.topic.replication.factor=1`. Check broker reachability, permissions and the requested replication factor for the connector's own topics before changing the input schema. The saved error alone doesn't establish which check failed.
