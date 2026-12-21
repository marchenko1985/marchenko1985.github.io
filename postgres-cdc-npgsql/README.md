# Using a .NET application as a PostgreSQL logical replication client

Suppose a request saves an order in PostgreSQL and publishes an event to Kafka. The database commits, the process dies and nobody gets the message. Reversing the calls gives us a different failure. Someone can receive an event for an order that never committed.

What surprised me was how little I needed to start consuming changes directly. Npgsql speaks PostgreSQL's replication protocol. A .NET console application can connect as a logical replication client, read committed changes and tell PostgreSQL how far it got. I can use the rows to update a report, feed a search index or publish events.

The interesting part is deciding **when it is safe to acknowledge a transaction**.

## The experiment

We wanted a report ready around midnight without scanning the entire day at midnight. Inserts had to stay cheap. An exchange-rate lookup on every insert was out of the question. The architecture notes favored a background SQL worker for simplicity. I built the change data capture (CDC) version to see what else a replication client could do.

The demo compressed hours into minutes. It grouped incoming rows by UTC ingestion minute and currency, accumulated the count, amount and sum of `amount * price`, then used a simulated FX lookup when a later minute appeared. A second connection wrote the results back to PostgreSQL. Only the input table was published, so writing the report didn't feed the consumer its own output.

That was enough to demonstrate the stream. It also exposed two independent problems.

- The consumer acknowledged each commit while the open minute was still in memory. A hard crash could lose rows PostgreSQL already considered processed.
- Seeing a later minute doesn't prove that the earlier one is complete. One transaction can start before midnight and commit after another transaction that started later. PostgreSQL's `now()` records transaction start. If traffic stops, the next minute might never arrive to trigger a flush.

I'd keep accumulating native totals durably and run FX conversion separately with a defined cutoff and a policy for late commits. Here's a smaller reconstruction that tackles the first problem and accepts late additions to an existing bucket.

## Run the consumer

I tested [Consumer.cs](Consumer.cs) with .NET 10, Npgsql 10.0.2 and PostgreSQL 16.4. Use a disposable database. The account setting this up needs permission to create the tables, publication and logical slot. The reader needs replication access, and the writer needs access to the output tables. The sample uses one connection string for both.

Check `SHOW wal_level;` first. It must be `logical`, which requires a server restart if changed. The server also needs a free replication slot and WAL sender. Set `DEMO_DB` to an Npgsql connection string for the same database you use with psql.

Save [setup.sql](setup.sql) and Consumer.cs in a working directory. Run the script once with psql's default autocommit. Creating the slot inside a transaction that already wrote the schema failed in my test.

```sh
psql -v ON_ERROR_STOP=1 -f setup.sql
dotnet new console -o reader --framework net10.0
cp Consumer.cs reader/Program.cs
cd reader
dotnet add package Npgsql --version 10.0.2
dotnet run
```

The two lines that matter most in the SQL are these.

```sql
CREATE PUBLICATION demo_pub FOR TABLE public.events WITH (publish = 'insert');
SELECT * FROM pg_create_logical_replication_slot('demo_slot', 'pgoutput');
```

The publication selects the table and operations. The persistent slot tracks progress and keeps required write-ahead log (WAL) available while the client is offline. The built-in pgoutput plugin encodes changes. The slot can start accumulating changes before the first client connects. It won't send a copy of rows that already existed when it was created.

## Read the stream

```csharp
await using var stream = new LogicalReplicationConnection(cs);
await stream.Open(ct);
var slot = new PgOutputReplicationSlot("demo_slot");
var options = new PgOutputReplicationOptions(
    "demo_pub", PgOutputProtocolVersion.V1, binary: true);

await foreach (var message in stream.StartReplication(slot, options, ct))
{
    // Consume each tuple here. Keep application values for the batch.
}
```

Constructing the slot object refers to the server-side slot by name. Reuse it across restarts. Silently creating a new slot when the old one disappears would leave an unexplained gap.

I initially left out `binary: true` and got an `InvalidCastException` casting the ID to `long`. With text output, `field.Get(ct)` returned a string. The original demo parsed values. Binary output gave me the expected CLR types for this schema.

For protocol version 1, the consumer clears a small batch on Begin, uses relation metadata to identify the source and reads each insert before advancing the stream. All columns here are required.

```csharp
var row = new Dictionary<string, object>();
await foreach (var field in insert.NewRow.WithCancellation(ct))
    row[field.GetFieldName()] = await field.Get(ct);
```

At Commit, the order is deliberate.

```csharp
await Apply(batch, writer, ct);
stream.SetReplicationStatus(commit.TransactionEndLsn);
await stream.SendStatusUpdate(ct);
```

The log sequence number (LSN) identifies a position in the WAL. I report the end of the transaction I just applied. A later server WAL position could cover work I haven't done yet.

## Make replay harmless

The writer opens one database transaction per source transaction. Each source event has an immutable, unique ID. The receipt and increment happen together.

```sql
WITH fresh AS (
  INSERT INTO public.applied_events VALUES ($1)
  ON CONFLICT DO NOTHING RETURNING id
)
INSERT INTO public.minute_totals AS t (bucket, currency, n, native_value)
SELECT date_trunc('minute', $2::timestamptz, 'UTC'), $3, 1, $4 FROM fresh
ON CONFLICT (bucket, currency) DO UPDATE
SET n = t.n + 1, native_value = t.native_value + excluded.native_value;
```

The parameters are event ID, ingestion time, currency and amount times price. On replay the receipt already exists. The CTE returns zero rows, so the increment never runs. An upsert on the minute alone would happily count the same event twice.

Try this from a second session.

```sql
BEGIN;
INSERT INTO events (ingested_at, amount, price, currency) VALUES
  ('2026-04-21 12:00:10+00', 2, 10, 'EUR'),
  ('2026-04-21 12:00:40+00', 3, 4, 'EUR');
COMMIT;
BEGIN;
INSERT INTO events (amount, price, currency) VALUES (1, 999, 'EUR');
ROLLBACK;
```

Once the consumer acknowledges the batch, run `SELECT * FROM minute_totals;`. I got two events and a native total of 32. The rolled-back row contributed nothing.

For the failure test I stopped the reader, temporarily inserted `return;` immediately after `await Apply(batch, writer, ct);` and started it again. Then I sent a late row.

```sql
INSERT INTO events (ingested_at, amount, price, currency)
VALUES ('2026-04-21 12:00:02+00', 1, 5, 'EUR');
```

The reader committed the result and exited before acknowledgement. The total was 37. I removed the temporary return and restarted. The reader acknowledged one replayed insert. The count stayed at three and the total stayed at 37.

This example assumes small transactions, stable IDs and append-only events. It keeps every receipt. A production version needs a retention policy tied to how far replay can go.

## Where I'd use this next

**Kafka.** If the event means “order placed”, I'd insert an outbox row with an event ID, order ID, event type and payload in the same transaction as the order. Publish inserts on that table. The .NET reader sends each event keyed by order ID and waits for broker acknowledgements for the entire batch before advancing the slot. A crash after Kafka accepts the event can still cause redelivery. Pass the event ID through and make downstream processing idempotent. Writing a local receipt before sending to Kafka would recreate the original failure window.

**Elasticsearch.** For a search projection I'd publish inserts, updates and deletes on the source table. Use the primary key as the document ID, preserve ordering per document and check every bulk response item before acknowledging. Deletes require a usable replica identity, normally the primary key. For updates, handle unchanged TOAST values explicitly or rebuild the document from current state. For an existing index build, coordinate a consistent initial snapshot with the start of replication so changes during the backfill aren't lost.

Those are applications of the pattern. The tested destination here was PostgreSQL.

## Don't forget the slot

```sql
SELECT slot_name, active, confirmed_flush_lsn,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS wal_span
FROM pg_replication_slots WHERE slot_name = 'demo_slot';
```

A disconnected reader can keep WAL on disk. Monitor the span and free space. If a retention limit invalidates a slot, plan for a rebuild. After the experiment stop the reader and remove its dedicated slot and publication.

```sql
SELECT pg_drop_replication_slot('demo_slot');
DROP PUBLICATION demo_pub;
```

References I would reopen are [Npgsql replication](https://www.npgsql.org/doc/replication.html) and [PostgreSQL logical decoding concepts](https://www.postgresql.org/docs/current/logicaldecoding-explanation.html).
