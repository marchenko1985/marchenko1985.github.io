# PostgreSQL internals through row versions, page inspection and vacuum

Why can a read change a page? Why does updating 11 rows start vacuum but leave the planner statistics alone? These experiments from the PostgreSQL 10 DBA2 course connect the physical page to what a transaction sees. The headings link to the original Russian lessons. See [DBA1](../dba1/README.md) for the administration exercises.

## [1. Isolation and statement snapshots](https://www.youtube.com/watch?v=xLfXYCpALNY)

The SQL standard distinguishes dirty reads, nonrepeatable reads and phantom rows. A dirty read sees an uncommitted write. A nonrepeatable read gets a different value for the same row. A phantom changes the set matching a predicate. There are also anomalies involving combinations of reads and writes where no serial order explains the result.

| PostgreSQL level | What to expect |
| --- | --- |
| Read Uncommitted | Behaves like Read Committed |
| Read Committed | Ordinary SELECT takes a new snapshot for each statement |
| Repeatable Read | A stable transaction snapshot also prevents phantom reads, but write skew remains possible |
| Serializable | Checks dependencies and can abort a transaction to prevent a serialization anomaly |

```sql
SHOW transaction_isolation;
SHOW default_transaction_isolation;
CREATE TABLE demo(id int PRIMARY KEY, value int);
INSERT INTO demo VALUES (1, 10);
SELECT pg_sleep(2), value FROM demo WHERE id = 1;
```

During the sleep, commit `UPDATE demo SET value = 20 WHERE id = 1;` in another session. The running SELECT sees 10. A new Read Committed SELECT sees 20. An updating statement can wait for another writer and recheck the predicate against the updated row. That differs from an ordinary snapshot read. Retry the whole transaction after a serialization failure.

## [2. Look at heap and index pages](https://www.youtube.com/watch?v=eP_lEFJFLzo)

Use an isolated database and an account authorized to inspect raw pages. A normal SELECT hides invisible tuples. The `pageinspect` extension exposes the physical contents, which can include old data. The following views target block zero of a tiny heap and the first leaf page of its newly created B-tree.

```sql
CREATE EXTENSION IF NOT EXISTS pageinspect;
CREATE TABLE t(id serial, s text);
CREATE INDEX t_s ON t(s);
CREATE VIEW t_v AS
SELECT lp, CASE lp_flags
    WHEN 0 THEN 'unused'
    WHEN 1 THEN 'normal'
    WHEN 2 THEN 'redirect to ' || lp_off
    WHEN 3 THEN 'dead'
END AS state, t_xmin, t_xmax, t_ctid,
       (t_infomask & 256) <> 0 AS xmin_committed,
       (t_infomask & 512) <> 0 AS xmin_invalid
FROM heap_page_items(get_raw_page('t', 0)) ORDER BY lp;

CREATE VIEW t_s_v AS SELECT itemoffset, ctid FROM bt_page_items('t_s', 1);
BEGIN;
INSERT INTO t(s) VALUES ('FOO');
SELECT * FROM t_v;
COMMIT;
SELECT * FROM t_v;
SELECT xmin, xmax, ctid, * FROM t;
SELECT * FROM t_v;
SELECT * FROM t_s_v;
SELECT lower, upper, special, pagesize FROM page_header(get_raw_page('t', 0));
```

### What changed after commit?

In the demonstration the immediate raw page inspection showed the same bits. The transaction’s outcome was recorded in transaction status storage (`pg_xact`). A later reader checked visibility and cached that outcome in hint bits. That is how a SELECT can dirty a page. The timing depends on the page and WAL state. The masks above illustrate individual flags. Interpret combined flags carefully, particularly for frozen tuples.

`t_xmin` identifies the inserting transaction, while `t_xmax` may describe deletion, update or a lock. `t_ctid` can point to a successor version. A savepoint creates a subtransaction that can have its own ID. Releasing the savepoint does not make its changes visible to other transactions before the outer commit.

### How the offsets fit

The standard page header takes 24 bytes. Item identifiers grow forward from the header to `lower`. Free space lies between `lower` and `upper`. Tuple data grows backward from `special`. An ordinary heap has no special area. Index pages can use it for access-method data. A heap TID such as `(0,1)` identifies block zero and item slot one. The B-tree’s block zero is metadata, which is why the index example starts at one.

## [3. Read a snapshot without allocating an ID](https://www.youtube.com/watch?v=C-Wjk6NqVCU)

A backend has a virtual transaction identifier even before it needs a permanent one. Calling `txid_current()` to investigate changes the experiment because that function assigns an ID when none exists. Inspect the optional ID first.

```sql
BEGIN;
SELECT txid_current_if_assigned();
SELECT txid_current_snapshot();
SELECT backend_xmin FROM pg_stat_activity WHERE pid = pg_backend_pid();
SELECT txid_current();
ROLLBACK;
```

In the course’s `xmin:xmax:xip_list` representation, transactions below the lower bound have finished but may have aborted. IDs at or above the upper bound were still in the future. The list identifies in-progress transactions between those bounds. Visibility also depends on the current transaction’s own commands and the tuple’s inserting and deleting transactions.

A read-only session can still retain a snapshot that prevents cleanup. Look for old `backend_xmin` values, long transactions and abandoned sessions. `idle_in_transaction_session_timeout` can limit idle transactions. The course also discussed `old_snapshot_threshold`, which was removed in PostgreSQL 17.

## [4. Follow a heap-only tuple update](https://www.youtube.com/watch?v=rfWAZ52KN4s)

A conventional update creates a new tuple and typically adds entries to each index. A HOT update can reuse the existing index entry when the new tuple fits on the same heap page and the update leaves indexed values unchanged. The PostgreSQL 10 example has an index on `s` only. Compare a change to `id` with a change to `s`.

```sql
UPDATE t SET id = id + 10 WHERE s = 'FOO';
SELECT * FROM t_v;
SELECT * FROM t_s_v;
UPDATE t SET s = 'BAR' WHERE s = 'FOO';
SELECT * FROM t_v;
SELECT * FROM t_s_v;
```

On PostgreSQL 17.12 I saw the first heap slot point to (0,2) after the first update while the only index entry still pointed to (0,1). After the second update the index also contained (0,3).

For the first update the index can still point to the root of a same-page chain. The second changes the key and needs an index entry for BAR. Do not infer heap order from B-tree order. Check `n_tup_hot_upd` and `n_tup_upd` in `pg_stat_user_tables` over a representative interval.

Reducing table `fillfactor` leaves room for updates at the cost of a larger initial heap. Page pruning can reclaim space locally and leave a redirect at a slot still referenced by an index. A dead slot may still need index cleanup. An unused slot can be allocated again.

## [5. Separate pruning, vacuum and analysis](https://www.youtube.com/watch?v=aHzIqZJDiOY)

Ordinary vacuum identifies dead versions that no remaining snapshot needs, cleans corresponding index entries as required, makes space reusable and maintains visibility and free-space information. All-visible pages can allow index-only scans to avoid heap reads. An ordinary vacuum usually leaves the allocated file available for reuse. `VACUUM FULL` instead needs a rewrite and an exclusive lock.

`ANALYZE` samples data to update the planner’s estimates. Cleaning old versions and collecting statistics answer different needs. Watch both.

```sql
SELECT relname, n_live_tup, n_dead_tup, n_mod_since_analyze,
       last_vacuum, last_autovacuum, last_analyze, last_autoanalyze
FROM pg_stat_user_tables WHERE relname = 't';
SELECT pid, phase, heap_blks_total, heap_blks_scanned
FROM pg_stat_progress_vacuum;
```

Progress rows disappear when the operation finishes. Cost delays spread I/O over time. A delay that is too conservative for the rate of change lets dead tuples accumulate.

## [6. Reproduce the 11-row autovacuum threshold](https://www.youtube.com/watch?v=JDqG8kHwrTY)

In the course’s example the launcher woke frequently and the cluster-wide settings were changed. This version scopes the thresholds to a single test table. Run it in a scratch database. The final statement re-enables normal maintenance for the table.

```sql
CREATE TABLE tvac(id serial, n numeric) WITH (
    autovacuum_enabled = false,
    autovacuum_vacuum_threshold = 0,
    autovacuum_vacuum_scale_factor = 0.01,
    autovacuum_analyze_threshold = 0,
    autovacuum_analyze_scale_factor = 0.02
);
INSERT INTO tvac(n) SELECT 1 FROM generate_series(1,1000);
-- PostgreSQL 15+ only. Flush the insert counters before resetting them with ANALYZE.
SELECT pg_stat_force_next_flush();
ANALYZE tvac;
UPDATE tvac SET n = n + 1 WHERE id <= 11;

SELECT pg_stat_force_next_flush(); -- PostgreSQL 15+ only
CREATE VIEW tvac_status AS
SELECT s.n_dead_tup, s.n_mod_since_analyze, c.reltuples,
       s.n_dead_tup > 0.01 * c.reltuples AS over_vacuum_threshold,
       s.n_mod_since_analyze > 0.02 * c.reltuples AS over_analyze_threshold,
       s.last_autovacuum, s.last_autoanalyze
FROM pg_stat_user_tables s JOIN pg_class c ON c.oid = s.relid
WHERE s.relid = 'tvac'::regclass;
SELECT * FROM tvac_status;
ALTER TABLE tvac RESET (autovacuum_enabled);
```

On PostgreSQL 17.12 my first run counted 1,011 changes since analysis. The 1,000 inserts reached the statistics system late. Flushing counters before ANALYZE and after the update gave 11 dead tuples and 11 modifications. The two flush calls assume autocommit and PostgreSQL 15 or later. For the older exercise omit those calls and allow statistics to settle between steps.

For updates and deletes in this example the trigger is a base threshold plus a scale factor times estimated rows. With 1,000 rows the thresholds were 10 and 20. The comparison is strictly greater. Eleven dead tuples exceeded 10 while eleven changes stayed below 20.

The recorded exercise showed zero dead tuples, then 11 while ordinary autovacuum was disabled, then zero with a populated `last_autovacuum`. Run `SELECT * FROM tvac_status;` again from a fresh transaction. Counters update asynchronously and page pruning can reduce them. The view illustrates the two chosen thresholds only. Later versions also have insert-driven vacuum triggers.

The launcher schedules workers across databases. A worker can process multiple eligible tables. Check `log_autovacuum_min_duration`, active workers, available I/O and whether old snapshots block removal. Lowering a per-table scale factor can help a large, frequently updated table. More workers alone may share the same overall cost budget. TOAST tables can have their own settings.

## [7. Prevent transaction ID wraparound](https://www.youtube.com/watch?v=jjV_f6KJ9JI)

PostgreSQL compares ordinary 32-bit transaction IDs in a circular range. Freezing lets old committed versions remain visible through future wraps. Inspect the oldest relation ages before tuning.

```sql
SELECT oid::regclass, age(relfrozenxid) AS xid_age
FROM pg_class WHERE relkind IN ('r','m','t')
ORDER BY xid_age DESC LIMIT 10;
```

`vacuum_freeze_min_age` controls eligibility for freezing. `vacuum_freeze_table_age` influences when vacuum scans more aggressively. `autovacuum_freeze_max_age` triggers protective work even when ordinary autovacuum is disabled. Treat repeated failed anti-wraparound vacuums as an availability risk.

## [8. Understand buffer eviction](https://www.youtube.com/watch?v=u64ZfwKoR-w)

A pin keeps a buffer from being repurposed while a backend uses it. Several backends can pin it. Content locks separately coordinate page access. Clock sweep skips pinned buffers, reduces positive usage counts and can reuse an unpinned buffer whose count reaches zero. A dirty victim must be written safely first.

The course suggested a quarter of RAM as a starting point for `shared_buffers` on a dedicated server. Consider the working set, the OS page cache, concurrent operations and container limits. A shared-buffer miss can still be served from OS memory. Temporary tables use session-local buffers up to `temp_buffers`. PostgreSQL 11 added automatic cache warming through `pg_prewarm`.

## [9. Relate a page LSN to recovery](https://www.youtube.com/watch?v=q-aQ3GxjAbc)

Write-ahead logging orders changes with log sequence numbers. WAL records occupy a logical byte stream split into segment files. An LSN comparison measures a distance in that stream, independent of segment recycling.

The key invariant is that WAL through a changed page’s LSN must reach durable storage before the page itself does. A synchronous commit ordinarily waits for WAL rather than every dirty data page. During recovery PostgreSQL starts from the checkpoint redo position and replays required records. A page already containing a change need not have it applied twice. Visibility rules keep aborted transactions from becoming committed rows.

## [10. Interpret checkpoint settings](https://www.youtube.com/watch?v=dO2RQ-35J2A)

The course listed `checkpoint_completion_target = 0.5`, `checkpoint_timeout = 5min` and `max_wal_size = 1GB`. Inspect the running server for actual values. The completion target spreads writes across an estimated checkpoint interval. WAL volume can force a checkpoint before the timeout, and the size setting is a soft limit. Increasing the interval may reduce repeated full-page images while increasing crash recovery work.

## [11. Choose the WAL level](https://www.youtube.com/watch?v=45nlw9uz0oU)

`minimal` supports crash recovery but omits information required for continuous archiving and streaming replication. `replica` supports physical standbys and recovery from archived WAL. `logical` adds information for logical decoding. The volume difference depends on the workload and replica identity. Check the intended backup and replication strategy before changing `wal_level`.
