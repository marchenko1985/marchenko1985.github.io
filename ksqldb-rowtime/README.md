# Two Kafka records have the same timestamp. Did we get the same event twice?

When we started introducing Kafka in 2020, I wanted to see what I could learn about a topic just by querying it. I found two small ksqlDB experiments in my notes. The first counted updates from riders. The second looked for records that landed in the same millisecond.

## Watch a count change

Here is a reduced version of the rider demo. Use a fresh topic in a scratch environment. Run the stream definition once, then leave the query running in one ksqlDB session.

```sql
CREATE STREAM rider_locations (
    profile_id VARCHAR,
    latitude DOUBLE,
    longitude DOUBLE
) WITH (KAFKA_TOPIC='rider_demo', VALUE_FORMAT='JSON', PARTITIONS=1);

SET 'auto.offset.reset' = 'earliest';

SELECT profile_id, COUNT(*) AS updates
FROM rider_locations
GROUP BY profile_id
EMIT CHANGES;
```

In a second session, send two updates for the same rider.

```sql
INSERT INTO rider_locations VALUES ('r1', 37.39, -122.06);
INSERT INTO rider_locations VALUES ('r1', 37.40, -122.08);
```

The count for `r1` reaches two. The query keeps running. Depending on buffering, you might see the intermediate count of one or just the latest count. I used `earliest` so a new query could read retained records produced before I opened the console.

## Change the grouping key

In the October experiment I had an existing Avro topic. Here is the same query with an example topic name. It assumes ksqlDB can retrieve the value schema from Schema Registry.

```sql
CREATE STREAM events WITH (KAFKA_TOPIC='demo_events', VALUE_FORMAT='AVRO');

SELECT ROWTIME, COUNT(*) AS records_at_ms
FROM events
GROUP BY ROWTIME
HAVING COUNT(*) > 1
EMIT CHANGES;
```

The timestamp in my follow-up query was `1602579932163`. The original query selected `*`. On ksqlDB versions that expose `ROWPARTITION` and `ROWOFFSET`, I would request them explicitly alongside the event ID. Assume the example schema has a field called `event_id`.

```sql
SELECT ROWTIME, ROWPARTITION, ROWOFFSET, event_id
FROM events
WHERE ROWTIME = 1602579932163
EMIT CHANGES;
```

Here is an invented result to show what I would look for. The original notes didn't include the returned rows.

| ROWTIME | Partition | Offset | Event ID |
| --- | ---: | ---: | --- |
| 1602579932163 | 0 | 41 | A |
| 1602579932163 | 1 | 41 | B |
| 1602579932163 | 1 | 42 | A |

All three records share a millisecond. Even the first two offsets match, because offsets are local to a partition. Within this topic, the partition and offset identify three distinct records. Only the first and third are candidates for a repeated business event, assuming the producer preserves the event ID across retries.

In this stream definition `ROWTIME` defaults to the Kafka record timestamp. Its meaning depends on the topic timestamp policy. A stream can also be configured to take its timestamp from a payload field. Check that before interpreting the time as the moment something happened.

I would run the unwindowed count on a short test topic. On a busy stream it can accumulate a key for every distinct millisecond. For duplicate detection I would instead group by a stable event ID, choose a time window based on the retry policy and decide how to handle late arrivals.
