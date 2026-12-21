# Who changed this row, what changed and when?

A user queues two tickets. A routing job assigns one. The user closes the other. Both the web process and the worker connect to PostgreSQL as the same database user.

An `updated_at` column tells me when the last write happened. An `updated_by` column might tell me who closed the second ticket. Neither tells me why a background job touched the first one or whether both changes started with the same request.

I explored this for an existing Rails application. The part we prototyped was getting the right identity to PostgreSQL across different ways of writing data. We never rolled out a complete audit system. For a new application I'd still start by separating two questions.

1. **Where can I observe every change I care about?**
2. **At that point, how do I know who caused it?**

## Start with a write that skips the usual code

A model callback is attractive because the application already knows the person, the action and often the reason. Then somebody writes this perfectly reasonable batch operation.

```ruby
Ticket.where(tenant_id: tenant_id, status: "open").update_all(status: "queued")
```

Rails sends a single SQL statement without instantiating each ticket. A model's `after_update` callback sees none of it. We found hundreds of places where writes could skip callbacks. Before picking a library, I'd look for bulk updates, imports, scheduled jobs, data migrations, console fixes and other services sharing the database.

| Where to capture | What it gives me | What I still have to solve |
| --- | --- | --- |
| Application service or model callback | Business intent, such as “approved a refund” | Every relevant writer must use that path. Keep the event in the same transaction if it must survive exactly when the change does. |
| PostgreSQL row trigger | Old and new values for each affected row on an instrumented table, including bulk SQL | Pass in the actor. Budget for extra writes and decide what happens when logging fails. |
| Change data capture (CDC) through logical decoding | A consumer can process committed changes asynchronously | Carry identity into the stream, handle lag, replay and failover, and decide which old values the consumer needs. |

For a handful of important tables I'd start with triggers and a small list of fields. I'd also record application events where intent matters. Seeing `status` change to `closed` doesn't tell me whether a customer withdrew a request or an automated cleanup ran.

## Carry the cause across the queue

Suppose the authenticated user starts a workflow. The request creates a job, which later creates another job. If every job just copies `current_user`, the audit history makes it look as though a person was at the keyboard all night. If it records only the last worker, I lose the person who started it.

Here is a reduced example of the context I'd want when the routing job writes.

```json
{
  "tenant": 7,
  "actor": "job:route",
  "initiator": "user:9",
  "trace": "req:1"
}
```

The **actor** did this write. The **initiator** started the chain. The **trace** groups related work across transactions. In a real queue I'd keep the job ID and attempt as well. For a periodic task the initiator can be a scheduler. For support impersonation I'd keep the authenticated operator and the effective user separately.

Set this up at the entry points. Request middleware derives the user from verified authentication. Enqueue middleware copies a small allowlist into the job. Worker middleware restores it, changes the actor and clears the context even on an exception. Here is the propagation rule in Ruby.

```ruby
def job_context(parent, job_name)
  {
    tenant: parent.fetch(:tenant),
    actor: "job:#{job_name}",
    initiator: parent[:initiator] || parent.fetch(:actor),
    trace: parent.fetch(:trace)
  }
end
```

The fallback to the parent actor matters on the first hop. Preserving the initiator matters on every subsequent hop. Test a two-job chain and a second unrelated request on the same worker thread.

One surprise in the prototype was that disabling part of the audit code still left a queue integration copying user and IP data into Redis. Another was a malformed user-agent string that broke writes during serialization. I'd omit request headers by default and inspect the actual queued payload, SQL logs, error reports and tracing spans. Column filtering in an audit table cannot protect data already copied to those systems.

## Put the context on the connection doing the write

Use one checked-out connection and an explicit transaction. Bind the JSON as a parameter. Here is the shape with a PostgreSQL driver that supports `$1` placeholders.

```sql
BEGIN;
SELECT set_config('demo.audit', $1, true);
UPDATE tickets SET status = 'queued'
WHERE tenant_id = $2 AND status = 'open';
COMMIT;
```

The last argument makes the setting transaction-local. In autocommit mode, a standalone `SELECT set_config(..., true)` finishes its transaction before the update starts. The setting is already gone. A session-wide setting creates the opposite problem when a pool lends that connection to the next request.

The trigger reads the value like this.

```sql
SELECT nullif(current_setting('demo.audit', true), '')::jsonb;
```

The second argument to `current_setting` allows an unknown setting. `nullif` handles the empty string a previously used connection can return after a reset.

The original prototype tried to avoid a round trip for every statement by installing context at transaction start. That missed changes made *after* `BEGIN`. For example, a service could open a transaction and only then enter a backfill block. We needed to check for a changed context before the next write, even inside an existing transaction.

## The savepoint bug

I expected leaving a nested application block to put everything back the way it was. The Ruby context was restored. The database still had the inner identity.

Try this in psql.

```sql
BEGIN;
SET LOCAL demo.actor = 'user:9';
SAVEPOINT inner_work;
SET LOCAL demo.actor = 'job:route';
RELEASE SAVEPOINT inner_work;
SELECT current_setting('demo.actor');  -- job:route
ROLLBACK;
```

Replace `RELEASE SAVEPOINT inner_work` with `ROLLBACK TO SAVEPOINT inner_work` and the result is `user:9`. Releasing a savepoint keeps its changes in the surrounding transaction. Rolling back to it undoes the setting along with the writes.

For a successful nested block, restore the outer context before the next write. On rollback, invalidate any application cache of what it thinks it sent. Otherwise the cache can say “already sent” while PostgreSQL has a different value. If a transaction is in an error state, roll it back to a usable point before attempting another SQL command.

## A small working audit trail

[Download audit.sql](audit.sql) and run it in a fresh psql session against a scratch database. It uses temporary tables and a temporary-schema function. The objects disappear on disconnect.

```bash
psql -X -q -d scratch -f audit.sql
```

I built this example separately from the Rails prototype and ran it on PostgreSQL 17.12 and 18.7. It simulates a change of actor inside one transaction to expose the savepoint issue. A real asynchronous worker would open its own transaction with the propagated context.

The trigger captures inserts, deletes and status changes. It ignores a change to the private note and an update that assigns the same status. This is the central part of the function, after checking the tenant and required context.

```sql
INSERT INTO pg_temp.changes
  (tenant_id, ticket_id, operation, old_status, new_status, actor, initiator, trace_id)
VALUES
  (tenant, ticket, TG_OP, OLD.status, NEW.status,
   ctx->>'actor', ctx->>'initiator', ctx->>'trace');
```

Here are the four surviving changes from one run, in local sequence order. The script also prints a timestamp and trace for each row.

| Sequence | Ticket | Change | Actor | Initiator |
| --- | --- | --- | --- | --- |
| 1 | 42 | open → queued | user:9 | |
| 2 | 43 | open → queued | user:9 | |
| 3 | 42 | queued → assigned | job:route | user:9 |
| 5 | 43 | queued → closed | user:9 | |

The missing 4 is deliberate. A delete inside a savepoint allocated a sequence value, then rolled back. Both the ticket and its history were restored. The sequence counter kept advancing. A gap alone doesn't prove somebody removed an audit record.

The script also checks that a whole transaction can roll back without leaving audit rows, that a reused connection has no previous actor and that a missing or mismatched context rejects an audited write. That last choice is a policy decision. For a legacy rollout I'd first count unattributed writes by source, then require identity on the paths where losing attribution is worse than refusing the operation.

## What “when” means

The sample stores `clock_timestamp()` when the trigger inserts the audit row. `now()` would give the start of the transaction, which can be minutes earlier. Neither gives commit time. Two concurrent transactions can allocate sequence values in one order and commit in the opposite order.

If the question is “what did the application attempt?”, a rolled-back audit row won't help. Record failed attempts separately. If the question is “in which order did committed transactions become visible in the change stream?”, keep the commit position from logical decoding.

## When I'd consider CDC

Moving processing off the request path doesn't make the application user appear in PostgreSQL's write-ahead log. One option we explored was a transactional logical message carrying the context. A compatible decoder and consumer have to read those messages alongside the row changes.

The savepoint example is a useful counterexample to emitting identity only once per transaction. Tickets 42 and 43 would both be attributed to the first actor. Either enforce one identity per transaction, emit context changes in stream order with rollback-aware handling, or write attributed events to an outbox in the same transaction and stream those rows instead.

I'd test the chosen decoder with a nested rollback, check which old columns are available under the table's replica identity, replay the same batch twice and see what happens when the consumer stops. A lagging replication slot can retain enough WAL to fill a disk. We didn't run that deployment experiment.

## What I'd require before shipping

- Keep the ordinary application role from modifying history directly. Use separate ownership and a narrowly scoped trigger function with a fixed, trusted search path. Check access to audit reads across tenants too.
- Treat the supplied actor as an assertion by the application. A client allowed to execute arbitrary SQL can set the same custom variable. Keep the database login as independent evidence. This demo doesn't provide tamper-proof records.
- Decide whether a backfill needs one entry per row or a summary with a reason, scope and count. A summary can't reconstruct every previous value. Also account for `TRUNCATE` separately because a row-level delete trigger won't see it.
- Benchmark a normal save and a large update with the real audit table, indexes and retention policy. The early local measurements covered passing context alone. They couldn't tell us what it would cost to write a hundred thousand audit rows.

The first test I'd bring to the next project is still the smallest one. Change the actor inside a transaction, let the inner work succeed, then make one more write outside the block. Read the history as the person investigating the incident. That last row is where our first design told a convincing but incorrect story.
