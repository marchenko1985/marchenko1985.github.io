# Processing requests in order per client with Kafka alone

A team I was helping had too many moving parts for what sounded like a small requirement. If a client sends documents 41 and 42, process 41 first. A problem with client A shouldn't stop every other client. Could we do that with Kafka and application code, leaving PostgreSQL, Redis and RabbitMQ out of the queue?

The demo worked with Kafka as the only durable service. The useful distinction was between **the order in which requests arrive, the order in which Kafka stores them and the order in which an external service finishes them**. We had to make decisions at all three points.

## Two topics and an HTTP receiver

The .NET experiment used Confluent.Kafka to provision topics and register a producer. The Go version had the working path through a receiver, partition workers and a small HTTP signing service. The signer returned a digest to simulate work. Here's a synthetic request.

```json
{"client":"a","number":41,"datetime":"2025-08-01T12:00:00Z","total":100}
```

For a local broker I'd recreate the topics like this.

```sh
kafka-topics.sh --bootstrap-server localhost:9092 --create \
  --topic messages --partitions 10 --replication-factor 1
kafka-topics.sh --bootstrap-server localhost:9092 --create \
  --topic numbers --partitions 1 --replication-factor 1 \
  --config cleanup.policy=compact
```

The single replica is for a local demo. The broker also needs transaction support configured for the available number of brokers.

The original Go setup script actually created 100 message partitions. The receiver only used ten. This is the whole routing function, using Go's `hash/fnv`.

```go
func partition(client string) int32 {
    h := fnv.New32a()
    h.Write([]byte(client))
    return int32(h.Sum32() % 10)
}
```

That explains why adding more workers wouldn't have helped. For a fresh implementation I'd use the client ID as the Kafka key with a consistent partitioner across producers. Either way, changing the mapping while old requests are in flight can put the same client on two workers. Drain or explicitly coordinate that migration.

The second topic answered a different question. After restarting the receiver, how do we know which numbers we've already accepted? Each record in `numbers` used the client ID as key and the latest accepted number as value. We rebuilt a map by reading the compacted topic at startup. Compaction is asynchronous, so expect to see several values for one key. Read committed records and catch up to the startup boundary before accepting traffic. Don't assume every offset still contains a visible record.

## Make acceptance one operation

The receiver checked the map, then wrote both records in a producer transaction. This is the shape of the operation, with error handling summarized.

```text
if number <= lastAccepted[client]: reject
begin transaction
  produce messages[partition(client)] = request
  produce numbers[key=client] = number
commit transaction
update lastAccepted[client]
return success
```

Initialize the transactional producer once, use a stable transactional ID per producer owner and configure downstream consumers with `isolation.level=read_committed`. Abort on an abortable failure and handle fatal producer errors before accepting more work. A consumer reading uncommitted records could otherwise act on an aborted request.

Two details matter if I rebuild this.

1. The comparison allows gaps. If 43 arrives after 41, the demo accepts 43 and subsequently rejects 42. A contiguous sequence needs an explicit first number and a check against `last + 1`. Decide whether to reject a gap for retry or hold it pending.
2. The Go mutex protected individual map accesses. Two HTTP handlers could read the same old value. Kafka transactions don't serialize those decisions. For a small service I'd run one admission loop owning the map and producer. With multiple receivers I'd first append requests keyed by client, then have one processor per assigned partition validate the sequence and atomically publish accepted work, update state and commit input offsets. The HTTP response then means queued for validation.

If the caller loses the HTTP response after commit, it may retry. Use a stable request ID and distinguish an identical retry from a different payload reusing the same number.

## The failure that makes ordering visible

We deliberately allowed a nonpositive total through the receiver. The processor rejected it. That gave us a way to stop a partition without taking down Kafka.

Each demo worker explicitly assigned one partition, disabled automatic commits and processed one record at a time. After signing successfully it committed the **next** offset.

```go
_, err := consumer.CommitOffsets([]kafka.TopicPartition{{
    Topic: m.TopicPartition.Topic,
    Partition: m.TopicPartition.Partition,
    Offset: m.TopicPartition.Offset + 1,
}})
```

Suppose offset 87 fails. The consumer may already be positioned at 88. Pausing stops delivery. Resuming alone can move on to 88. The demo exposed status and seek controls so we could reposition the worker. For a transient failure I'd pause, keep polling as required, seek back to 87 and resume after backoff. For permanently invalid data, retrying the unchanged record forever can't help. Decide who may repair or explicitly skip it and record that decision.

I found a hole in the saved Go loop. It paused on malformed JSON and validation errors, but a signer error just logged and continued. If 88 succeeded and committed 89, a restart would skip 87. All failures requiring ordered retry need the same stop-and-retry behavior. If the signer succeeded just before a crash, the call may run twice. Give the signer an idempotency key such as client plus number.

## Can we isolate a blocked client?

A pause affects everyone sharing that partition. A separate Java Kafka Streams experiment used a table of blocked clients. The central operation looked like this with string keys and values.

```java
KTable<String, String> blocks = builder.table("blocks");
KStream<String, String> orders = builder.stream("orders");
orders.leftJoin(blocks, (order, state) ->
        new Enriched(order, "blocked".equals(state)))
    .split()
    .branch((k, v) -> !v.blocked, Branched.withConsumer(s ->
        s.mapValues(v -> v.order).to("processing")))
    .branch((k, v) -> v.blocked, Branched.withConsumer(s ->
        s.mapValues(v -> v.order).to("quarantine")));
```

Here `Enriched` holds the order and a boolean. Both inputs must be keyed by client and co-partitioned. The join observes the block state available when it processes the order. A later block won't recall work already routed.

Unblocking is the hard part. If 42 is in quarantine, letting 43 straight through defeats the point. I'd keep the client in a draining state, route new arrivals behind the backlog and reopen only after the worker confirms the last pending sequence. That handoff was outside the router demo.

## Tests I'd repeat

- Send 41, 42 and 43 for A with an invalid total on 42. Verify 43 cannot finish. Send B on another partition and C on A's partition to expose the scope of the pause.
- Fail the signer once on 42. Verify the next successful call for A is 42. Kill the worker after that call but before committing and check that replay doesn't duplicate the effect.
- Restart the receiver and resend 41. Then send the same new number concurrently from two connections. These test recovery and admission separately.

The [S3 and Lambda version](../s3-callback-queue/README.md) makes the same ordering problem visible in a different place. There the callbacks themselves can arrive out of order.
