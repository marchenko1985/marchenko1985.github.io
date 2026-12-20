# PostgreSQL administration with psql, catalogs and two sessions

I took these notes while following the Russian-language DBA1 course. Each heading links to the corresponding lesson. I used PostgreSQL 12 on Ubuntu for the package examples. The [two-node lab](../postgres-notes/README.md) records my measurements and the failure I hit during promotion. [DBA2](../dba2/README.md) looks inside the pages and WAL.

## [1. Install and control a cluster](https://www.youtube.com/watch?v=38Mz_ZLxSUU&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=2)

The course built from source. For exercises I tested a shorter path inside a disposable Ubuntu container with the following commands as root.

```bash
apt update
apt install -y postgresql postgresql-contrib sudo
pg_lsclusters
pg_ctlcluster 12 main start
sudo -u postgres psql -c 'select 1'
```

Use the version and cluster name from `pg_lsclusters`. The contrib package makes extension files available. Install individual extensions in the database that needs them.

A source install gave me separate control over binaries and data. With the [build prerequisites](https://wiki.postgresql.org/wiki/Compile_and_Install_from_source_code) in place, the [source installation](https://www.postgresql.org/docs/current/install-short.html) used `./configure`, `make` and `make install` under `/usr/local/pgsql`. Give the cluster owner an empty writable data directory. Run the following as that unprivileged account.

```bash
export PATH=/usr/local/pgsql/bin:$PATH
export PGDATA=/usr/local/pgsql/data
initdb -D "$PGDATA" --auth-local=peer --auth-host=scram-sha-256
pg_ctl -D "$PGDATA" -l "$HOME/postgres.log" start
createdb test
psql test -c 'select 1'
pg_ctl -D "$PGDATA" stop -m fast
```

Smart shutdown waits for sessions to finish. Fast disconnects them and rolls back active transactions. Immediate shutdown leaves recovery work for startup. Never initialize over an existing cluster.

## [2. Work inside psql](https://www.youtube.com/watch?v=1W6l8WupZiM&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=3)

`psql -h HOST -p PORT -U ROLE -d DB` fixes all four connection parameters. With no host on Unix, psql usually uses a local socket. `\conninfo` shows where the session actually landed.

| Task | Command |
| --- | --- |
| List databases and change connection | `\l`, `\c dbname` |
| Find a meta-command or SQL syntax | `\?`, `\? variables`, `\h CREATE TABLE` |
| Inspect tables and storage details | `\dt`, `\d+ tablename` |
| Expand one result or toggle vertical output | `\gx`, `\x` |
| Toggle headers and footers, then alignment | `\t`, `\a` |
| Change the field separator | `\pset fieldsep ','` |
| Run a local command | `\! pwd` |
| Send results to a client file and return to the terminal | `\o test.txt`, then `\o` |
| Include a client script or exit | `\i file.sql`, `\q` |

The unaligned format does not handle CSV quoting. Use `\copy` with CSV for export. Startup files such as `~/.psqlrc` affect interactive output. For a repeatable script use `psql -X -v ON_ERROR_STOP=1 -f file.sql`. Keep sensitive values out of `~/.psql_history`.

```sql
\set target pg_class
\set kind r
SELECT count(*) FROM pg_catalog.:"target" WHERE relkind = :'kind';
```

The double quotes request identifier quoting and the single quotes request literal quoting. Unquoted `:name` substitutes raw text.

## [3. Trace a configuration value](https://www.youtube.com/watch?v=BY4UGcFn9GU&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=4)

I appended `work_mem=12MB` and another assignment to the configuration. Both entries appeared in `pg_file_settings`, but only the later valid one won. Look at the input files and the current backend separately.

```sql
SHOW config_file;
SHOW data_directory;
SELECT sourcefile, sourceline, name, setting, applied, error
FROM pg_file_settings
WHERE name = 'work_mem' OR error IS NOT NULL ORDER BY seqno;
SELECT name, setting, unit, boot_val, reset_val, source, context, pending_restart
FROM pg_settings WHERE name IN ('work_mem', 'listen_addresses');
```

- `boot_val` is the compiled default. `reset_val` is what `RESET` restores in this session. A database, role or session setting can override a file.
- `ALTER SYSTEM SET work_mem = '16MB'` writes `postgresql.auto.conf`. It is read after `postgresql.conf`. `ALTER SYSTEM RESET work_mem` removes that override. Both require a reload for a reloadable setting. These commands run outside a transaction.
- `SELECT pg_reload_conf();` requests a reload. Check for parser errors and `pending_restart` afterward. Parameters with `context = 'postmaster'` such as `listen_addresses` require a restart. Some backend settings apply to new connections only.
- `SET LOCAL` ends with the transaction. A normal `SET` persists in the session after commit, which matters with pooled connections.

For an application-specific parameter I used a dotted name. The second argument to `current_setting` avoids an exception when the name is missing.

```sql
SELECT coalesce(current_setting('myapp.currency_code', true),
                set_config('myapp.currency_code', 'RUB', false));
```

The final false gives the value session scope. It does not change the configuration files.

## [4. Follow a query through the server](https://www.youtube.com/watch?v=JUcwkizO--Y&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=5)

The postmaster accepts a connection and normally starts a backend for it. The backend parses SQL, resolves object names and types, rewrites the query using rules and views, plans it using statistics, then executes the plan against a snapshot. `EXPLAIN` shows estimates. `EXPLAIN ANALYZE` actually executes the statement, including writes.

Each backend has private working memory. Sorts and hashes in the same plan can each allocate memory and parallel workers can multiply that cost. Shared buffers cache relation pages across sessions. Temporary files can indicate an operation spilled to disk, even on a machine with plenty of free RAM.

## [5. Observe two versions of one row](https://www.youtube.com/watch?v=OW1MPSkCOro&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=6)

In a scratch database create the row before opening either transaction.

```sql
CREATE TABLE t(s text);
INSERT INTO t VALUES ('first');
```

In session A use `BEGIN ISOLATION LEVEL READ COMMITTED;` and `SELECT s, xmin, xmax, ctid FROM t;`. Leave the transaction open. In B run the following.

```sql
BEGIN;
UPDATE t SET s = 'second';
SELECT s, xmin, xmax, ctid FROM t;
```

B sees its own new version. A still sees the first version with a changed `xmax`. Run `COMMIT;` in B and repeat A’s query. A now sees the new tuple because Read Committed takes a new snapshot per statement. Finish A with `COMMIT;`.

`xmin` identifies the inserting transaction. `xmax` can also encode a row lock. A zero on the new row does not mean commit cleared the old tuple’s header. A conflicting update waits for B, while a normal reader can use the earlier version.

Repeatable Read retains the transaction snapshot established by the first qualifying statement. Serializable additionally checks for dependencies that could prevent a serial execution. Be prepared to retry the entire transaction. Long snapshots delay reclamation of obsolete versions.

## [6. Relate buffers, checkpoints and WAL](https://www.youtube.com/watch?v=a5ymkoWD7fA&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=7)

A change makes a cached page dirty. Before PostgreSQL writes that page to its data file, it must flush the corresponding write-ahead log record. A normal synchronous commit can therefore finish before the table page reaches disk. Crash recovery replays WAL starting from the checkpoint’s redo position.

```sql
SELECT pg_current_wal_lsn() AS before_lsn \gset
UPDATE t SET s = 'third';
SELECT pg_wal_lsn_diff(pg_current_wal_lsn(), :'before_lsn') AS bytes;
SELECT name, size, modification FROM pg_ls_waldir() ORDER BY name DESC LIMIT 5;
```

The distance is cluster-wide. Other writers and full-page images can affect it. Listing WAL files requires suitable privileges. The WAL writer flushes WAL, the background writer makes buffers available, and the checkpointer writes dirty pages for checkpoints. Recycling a segment is independent of whether an individual transaction committed.

## [7. Predict where a new object will appear](https://www.youtube.com/watch?v=fXALI61g3dQ&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=8)

A cluster contains several databases. Roles and tablespace definitions are shared. Schemas group objects inside a database. A connection works in one database at a time.

```sql
SELECT datname, datistemplate, datallowconn FROM pg_database;
SHOW search_path;
SELECT current_schema(), current_schemas(true);
```

The course installed `pgcrypto` in `template1`, switched back to `postgres` and created `acme`. New databases cloned from that template inherited the extension. Existing databases did not. Leave `template0` as the clean baseline. For a one-off experiment I prefer creating the extension only in the target database.

Unqualified names are resolved in search-path order. The first valid explicit schema also determines where unqualified creations are attempted. `pg_catalog` is searched implicitly and temporary relations can shadow ordinary tables. A schema writable by someone else in a trusted search path can change which object a query uses. Check privileges on `public`, especially after upgrading an older cluster.

To rename the test database, connect to a different database and use `ALTER DATABASE acme RENAME TO foo;` with no active connections to the target.

## [8. Resolve catalog identifiers](https://www.youtube.com/watch?v=szkSbtMSQQ4&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=9)

psql’s `\set ECHO_HIDDEN on` displays the catalog queries behind many backslash commands. The `regclass`, `regtype` and `regnamespace` casts make numeric identifiers readable.

```sql
SELECT a.attnum, a.attname, a.atttypid::regtype AS type
FROM pg_attribute AS a
WHERE a.attrelid = 'pg_catalog.pg_class'::regclass
  AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY a.attnum;
```

The positive-number filter removes system columns. A dropped column can retain its slot. An OID identifies a catalog object in context and can change after dump and restore. Use schema-qualified names in portable scripts.

## [9. Locate objects using a tablespace](https://www.youtube.com/watch?v=XKhoGe9oSNU&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=10)

A tablespace maps storage to another location on the **server**. A custom location needs to be empty and owned by the server account. I first looked up an OID and copied the number into later queries. Joining the catalog is less error-prone.

```sql
SELECT t.spcname, d.datname
FROM (SELECT * FROM pg_tablespace WHERE spcname <> 'pg_global') t
CROSS JOIN LATERAL pg_tablespace_databases(t.oid) AS x(dbid)
JOIN pg_database d ON d.oid = x.dbid;
SELECT oid::regclass, reltablespace FROM pg_class WHERE reltablespace <> 0;
```

`reltablespace = 0` means use the database default. Check objects in each database before removing a tablespace. `ALTER TABLE ... SET TABLESPACE` moves the data and can require substantial time, space and locking. Indexes have their own placement. Moving a database default moves objects using the old default, leaving explicitly separate tablespaces alone.

A tablespace is part of the same cluster and recovery history. Losing its disk can compromise the cluster. Include every location in the backup plan and verify filesystem durability semantics.

## [10. Find the bytes behind a table](https://www.youtube.com/watch?v=P0lunPuJnkk&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=11)

A relation’s main fork holds data. The free-space map tracks room for new tuples, the visibility map marks all-visible and all-frozen heap pages, and unlogged relations also have an initialization fork. Large forks split into numbered segments. A rewrite can change a filenode while preserving the relation OID.

I tried storing a large power as text. Inspect the heap and its TOAST relation independently instead of assuming a particular total size.

```sql
CREATE TABLE demo(s text);
INSERT INTO demo VALUES ('hello');
INSERT INTO demo SELECT (123456789::numeric ^ 12345::numeric)::text;
SELECT max(length(s)) FROM demo;
SELECT pg_relation_filepath(oid), pg_relation_size(oid) AS heap,
       reltoastrelid::regclass AS toast, pg_relation_size(reltoastrelid) AS toast_heap,
       pg_total_relation_size(oid) AS total
FROM pg_class WHERE oid = 'demo'::regclass;
```

The lecture expected 131,072 bytes total. I did not reproduce that exact number in 2021. A repeat on PostgreSQL 17.12 did match it, with 99,890 characters, 8,192 bytes of heap and 81,920 bytes of TOAST heap. The total also counts indexes and auxiliary forks. My original file inspection showed an 8 KB main heap and a roughly 152 KB TOAST file. `oid2name` helped identify filenodes. `pg_relation_filepath` avoids hard-coded database OIDs and tablespace paths.

`\d+ demo` shows storage policy. `PLAIN` keeps data inline, `MAIN` favors inline compression, `EXTERNAL` allows external storage without compression, and `EXTENDED` allows both. Changing storage policy affects future writes. It does not immediately rewrite existing rows.

## [11. Find a blocked session](https://www.youtube.com/watch?v=YSZ-3PuIiKk&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=12)

When a second update stopped returning, I inspected it from a third connection. A session can be active while waiting on a lock. Its blocker can be idle in a transaction.

```sql
SELECT pid, state, wait_event_type, wait_event,
       pg_blocking_pids(pid) AS blockers, now() - xact_start AS age
FROM pg_stat_activity
WHERE datname = current_database() AND pid <> pg_backend_pid()
ORDER BY xact_start;
```

Check the owning transaction before intervening. Cancelling a statement leaves its session connected. An idle transaction can retain locks until commit or rollback.

For CPU and I/O I started with `top`, `iostat` and `vmstat`, then matched the backend PID. `pg_stat_all_tables` shows table activity, `pg_stat_statements` aggregates normalized statements, `pg_buffercache` reports cached pages and `track_io_timing` enables timing statistics at some cost. Compare counter deltas over a known interval.

For logging, inspect `pg_settings.context` and `pending_restart`. `logging_collector` requires startup configuration. `log_min_duration_statement` can be scoped more narrowly. The demo used zero to log everything and `%p` in `log_line_prefix` to correlate PIDs. Logging all statements can capture sensitive values and consume disk quickly. Choose a limited window, check rotation and restore previous settings.

## [12. Measure bloat before rebuilding](https://www.youtube.com/watch?v=j6IinAiKIlk&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=13)

Ordinary vacuum reclaims reusable space, updates visibility information and freezes old tuples. `ANALYZE` updates planner statistics. `VACUUM FULL` rewrites a table under an exclusive lock and needs extra disk space. Vacuuming alone need not reduce the size shown by the filesystem.

In the exercise I changed an indexed value on half the rows. Compare the same measurements before and after the update in an isolated database with `pgstattuple` available.

```sql
CREATE EXTENSION IF NOT EXISTS pgstattuple;
CREATE TABLE bloat(id serial, s text);
INSERT INTO bloat(s) SELECT i::text FROM generate_series(1,100000) AS g(i);
CREATE INDEX bloat_s_idx ON bloat(s);
SELECT tuple_percent, dead_tuple_percent, free_percent FROM pgstattuple('bloat');
SELECT avg_leaf_density, leaf_fragmentation FROM pgstatindex('bloat_s_idx');
UPDATE bloat SET s = s || '!' WHERE id % 2 = 0;
SELECT tuple_percent, dead_tuple_percent, free_percent FROM pgstattuple('bloat');
SELECT avg_leaf_density, leaf_fragmentation FROM pgstatindex('bloat_s_idx');
```

On PostgreSQL 17.12 the live tuple percentage fell from 76.61 to 51.83 and average leaf density from 89.83 to 67.57. Leaf fragmentation rose from 0 to 49.91%. Updating 50% of rows does not guarantee 50% density. Page layout, pruning and background maintenance affect the result. `pgstattuple_approx` can avoid scanning all-visible pages. Check workload and reuse before choosing a rewrite or reindex. A concurrent index build can fail and leave an invalid index. For a unique constraint build a suitable unique index concurrently first and attach it with `USING INDEX` in a separate step.

## [13. Distinguish login, membership and ownership](https://www.youtube.com/watch?v=WPvaaXNI_t4&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=14)

Roles can own objects, receive grants and belong to other roles. `LOGIN` allows a role to authenticate. The course used Alice and Bob as login roles and a separate role for privileges. Inspect `\du` and compare `session_user` with `current_user` before and after `SET ROLE`. `RESET ROLE` returns to the original effective identity in the usual login case.

Membership can allow inherited privileges or explicit switching. Check the version-specific membership options. The ability to administer membership differs from the ability to grant an object privilege. Before removing a role check its objects, grants and default privileges in each database.

## [14. Explain an unexpected permission denial](https://www.youtube.com/watch?v=Kqr6peCmLB8&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=15)

Bob could have table-level `SELECT` and still fail at the schema boundary. The owner of a table may lack authority to grant access to its schema. Check the database, schema and object separately.

```sql
SELECT has_database_privilege(current_database(), 'CONNECT'),
       has_schema_privilege('public', 'USAGE'),
       has_table_privilege('pg_catalog.pg_class', 'SELECT');
```

`USAGE` allows name resolution. `CREATE` permits new objects. A column-specific grant can allow `SELECT id` while `SELECT *` fails. A serial default may also require sequence access. Use `\dn+`, `\dp` and `\ddp` to inspect grants.

`PUBLIC` includes every role. Revoking a direct grant does not remove an equivalent privilege received through membership or PUBLIC. `WITH GRANT OPTION` controls delegation. `ALTER DEFAULT PRIVILEGES FOR ROLE alice IN SCHEMA app GRANT SELECT ON TABLES TO readers` applies to **future** objects Alice creates. Existing tables need a separate grant.

## [15. Separate row visibility from permitted writes](https://www.youtube.com/watch?v=vJfGRQZ58_s&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=16)

The original section stopped at the two predicates. `USING` governs existing rows an operation can see or target. `WITH CHECK` governs proposed rows after insertion or update. An update can need both. When row security is enabled and no applicable policy permits access, ordinary users get default deny. Test with an actual restricted role because owners normally bypass row security. I did not record a policy experiment here.

## [16. Diagnose authentication in order](https://www.youtube.com/watch?v=-R2iNKuMdmk&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=17)

1. Check the socket or TCP listener, port, network path and TLS requirements.
2. Use `SHOW hba_file` and inspect `pg_hba_file_rules` in line order. The first matching entry decides authentication. A failed attempt does not fall through.
3. Match the connection type, database, role and client network. `local` means Unix socket, `hostssl` requires TLS and `replication` in the database field matches physical replication connections.
4. Check the method. `peer` asks the OS for the socket client identity. `pg_ident.conf` can map external names to roles. For password authentication check SCRAM support on both ends. Use `\password` to avoid typing a literal in SQL history.
5. Once authenticated, the role still needs `LOGIN` and permission to connect to the target database.

For noninteractive libpq clients a private password file uses host, port, database, user and password in that order. On Unix restrict it to the owner. Avoid `trust` on reachable networks. It skips authentication entirely.

## [17. Choose a restore target before a backup format](https://www.youtube.com/watch?v=-V4zzgOVSjg&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=18)

`COPY` moves rows for a table or query. `\copy` opens the file on the psql client. Neither captures the whole schema. `pg_dump` snapshots a database and `pg_dumpall --globals-only` covers cluster roles and tablespaces. Plain SQL goes to psql. Custom and directory archives go to `pg_restore`, which can list contents and restore selected objects in parallel. Directory format supports parallel dump too.

For a physical cluster use a clean shutdown copy or a consistent base backup with the required WAL. Include tablespaces and configuration stored outside the data directory. A base backup plus a continuous WAL archive supports recovery to a chosen target. Test the restore in a separate location. Check timeline history, the recovery target and whether connections could accidentally reach production.

`archive_command` must report success only after a durable copy. A failing archive or a stalled replication slot can fill `pg_wal`. `archive_timeout` can force segment switches during light activity. Check `pg_stat_archiver` and slot retention instead of deleting segments manually.

## [18. Locate replication lag and plan promotion](https://www.youtube.com/watch?v=03wNXENAbIk&list=PLaFqU3KCWw6JhHBp07QSu9uE8zahhKnTn&index=19)

```sql
SELECT application_name, state, sync_state, sent_lsn, write_lsn, flush_lsn,
       replay_lsn, pg_wal_lsn_diff(sent_lsn, replay_lsn) AS sent_not_replayed
FROM pg_stat_replication;
```

The gaps separate transport, operating system writes, durable flushes and replay. Bytes are not seconds. Physical replication copies the cluster. A standby can serve reads, but replay can conflict with old snapshots. Feedback can avoid some cancellations at the cost of delaying cleanup on the primary.

Fence the previous primary before promoting a standby. Redirect clients separately. Once histories diverge, restarting the old primary as a standby is insufficient. Check the prerequisites for `pg_rewind` or initialize from a new base backup.

Logical replication publishes changes to selected tables. Updates and deletes need a suitable replica identity, usually the primary key. Schema changes and sequences need separate planning. Inspect `\dRs` and `pg_stat_subscription`. A conflicting target row can stop apply until resolved. When retiring a subscription verify that its remote slot was removed so it cannot keep accumulating WAL.
