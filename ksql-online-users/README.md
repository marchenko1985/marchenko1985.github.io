# Can a ksqlDB session window tell us who is online?

I wanted several services to share a cheap answer to “is this user online?” Connection events were already a natural fit for Kafka. Could we maintain one table from those events and let everyone else read it?

In April 2020 I tried a small Avro topic called `demo`. Each event carried a username and a platform, for example `{"username":"alex","platform":"desktop"}`. Here is the query from the experiment with the output name simplified and the original Avro naming options omitted.

```sql
CREATE STREAM demo (username VARCHAR, platform VARCHAR)
  WITH (KAFKA_TOPIC='demo', VALUE_FORMAT='Avro');

CREATE TABLE user_online AS
SELECT username, platform
FROM demo WINDOW SESSION (30 SECONDS)
GROUP BY username, platform
HAVING COUNT(*) = 1;
```

## Send a second event

This is a walkthrough of the predicate, reconstructed from the query. I didn't find a captured result stream. The exact SQL syntax was experimental and can vary by ksqlDB version.

| Event time | Event | Effect on the session |
| --- | --- | --- |
| 12:00:00 | Alex connects on desktop | Count 1 passes |
| 12:00:10 | Another desktop event | Count 2 fails |
| 12:00:15 | Alex connects on mobile | A separate group passes |
| 12:01:00 | Another desktop event | The gap starts a new desktop session |

A count of one identifies a session with one event. It can exclude the user sending the most frequent updates. And if the first event is the only one, thirty seconds of silence won't send a logout event to a downstream consumer. A session gap tells the engine how to group records.

## What I'd try next

First decide what the connection event means. One connect followed by silence could be an idle browser or a dead connection. No query can distinguish them from that input alone.

If clients can send a heartbeat every ten seconds, keep the latest observed time per user and platform. Here's a replacement design using a numeric event timestamp in milliseconds and a new input stream.

```sql
CREATE TABLE last_seen AS
SELECT username, platform, MAX(seen_at_ms) AS last_seen_ms
FROM heartbeats
GROUP BY username, platform
EMIT CHANGES;
```

Use a trusted server timestamp so a client clock in the future can't keep a user online. Taking the maximum also prevents a delayed older heartbeat from moving the timestamp backwards.

At read time, treat a platform as online while `now_ms < last_seen_ms + 30000`. For the whole user, accept any active platform. Test that the status changes at exactly 30 seconds even when no records arrive.

If other services need an offline **event**, schedule an expiry for each key. When it fires, check that the stored timestamp still matches the one that scheduled it. Otherwise a timer from the first heartbeat can mark a freshly active user offline.
