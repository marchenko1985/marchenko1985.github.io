# PostgreSQL 12 on Ubuntu: pgbench, backup sizes and a failed switchback

My two-node replication test worked in one direction. After promotion I tried to reverse it and discovered what my backup left out. Ubuntu stored the database under `/var/lib/postgresql/12/main` and the server configuration under `/etc/postgresql/12/main`. Copying the data directory did not make the promoted server accept replication connections.

## Getting a connection

I installed `postgresql` and `postgresql-contrib` on Ubuntu and set the local timezone to Kyiv (then named `Europe/Kiev`). PostgreSQL rejected my first `pg_hba.conf` rule because `peer` works only with local sockets. For TCP use a password method such as SCRAM with a compatible role password and limit the source range.

![Host authentication rules in the original lab](image-20210504-072915.png)

```sql
SHOW hba_file;
SHOW listen_addresses;
SELECT line_number, error FROM pg_hba_file_rules WHERE error IS NOT NULL;
SELECT line_number, type, database, user_name, address, auth_method
FROM pg_hba_file_rules ORDER BY line_number;
SELECT pg_reload_conf();
```

The view shows the file on disk even before reload. I still could not connect after reloading because the server was listening only on loopback. A change to `listen_addresses` needs a restart. The broad trust rules from this disposable lab would permit unauthenticated connections.

## [pgbench experiment](https://www.youtube.com/watch?v=sE4YDcoONjQ)

I created a disposable database as the local PostgreSQL administrator. Initialization recreates benchmark tables. In a second terminal I watched `free -m`.

```bash
createdb sample
pgbench -i -s 50 sample
pgbench -c 10 -j 2 -t 10000 sample
```

The default TPC-B-like workload ran 10,000 transactions per client with ten clients and two threads. All 100,000 completed. The initial average latency was 1.946 ms and throughput excluding connection setup was 5,139.000224 TPS.

| Run | TPS |
| --- | ---: |
| Initial `shared_buffers = 128MB` including connections | 5,138.114222 |
| After increasing `shared_buffers` to 512 MB and restarting | 5,347.684715 |
| After also lowering `effective_cache_size` from 4 GB to 512 MB | 5,173.036936 |

I noticed more memory in use after the restart. `effective_cache_size` estimates cache available to the planner. It does not reserve that memory. These were single runs with different cache histories, so I would repeat them before attributing the change to a setting.

## [Logical and physical backups](https://www.youtube.com/watch?v=4-6ks0UkMYA)

I ran the dumps under the local `postgres` account. Each restore below assumes a separate empty target database.

| Format | Dump | Restore | Size observed |
| --- | --- | --- | ---: |
| SQL | `pg_dump -f sample.sql sample` | `psql -X -d restored -f sample.sql` | 472 MB |
| Custom | `pg_dump -Fc -f sample.dump sample` | `pg_restore -j 2 -d restored sample.dump` | 18 MB |
| Directory | `pg_dump -Fd -j 2 -f sampledir sample` | `pg_restore -j 2 -d restored sampledir` | 18 MB |

The directory format suited this case because both dump and restore could run in parallel. The tool creates the directory and writes `toc.dat` and compressed data files. Custom format supports selective parallel restore in a single archive.

![Comparison of PostgreSQL dump formats](image-20210504-075713.png)

- Save roles and tablespaces separately with `pg_dumpall --globals-only > globals.sql`. Protect this file because role definitions can include password hashes.
- When restoring with different owners, consider `--no-owner` and `--no-privileges`. Check grants afterward.
- Use `--schema-only` or `--data-only` for separate phases and `-n` or `-t` to select schemas or tables. A partial dump can omit dependencies.
- A physical `pg_basebackup` covers the cluster. Plain format is convenient for initializing a standby. Tar format is useful for storing the backup. In either case preserve external configuration separately.

## [What a commit waits for](https://www.youtube.com/watch?v=M9GGeLZTNzY)

With synchronous standbys configured, `FIRST n` selects by priority and `ANY n` waits for a quorum. The session’s `synchronous_commit` determines the acknowledgment it requires.

| Setting | Wait condition |
| --- | --- |
| `off` | No wait for local WAL flush |
| `local` | Local durable WAL |
| `remote_write` | Local flush and remote operating system write, potentially still cached |
| `on` | Local and required remote WAL flushes |
| `remote_apply` | Required standbys have also replayed the change |

![PostgreSQL replication monitoring in the lab](image-20210504-083856.png)

## [Two nodes](https://www.youtube.com/watch?v=LvDHdgQqaQw) and [manual failover](https://www.youtube.com/watch?v=lSuDECXKn2A)

I explored repmgr, including its own database, role and `shared_preload_libraries` setting. The manual test used streaming replication directly. The primary needed `wal_level = replica`, enough `max_wal_senders`, an authenticated replication rule and a listener accessible to the standby. A dummy archive command returning success discards WAL and provides no recovery archive.

I used a replication role to seed a fresh, empty standby data directory. `-Xs` streams WAL during the copy. `-R` writes standby connection settings and creates `standby.signal`.

```bash
pg_basebackup -h primary.example.org -p 5432 -U replicator -D ./standby -Fp -Xs -R
```

After starting the second cluster, `SELECT client_addr, state FROM pg_stat_replication;` on the primary showed `streaming`. On the standby `SELECT pg_is_in_recovery();` returned true. The whole cluster replicated.

In the experiment `pg_ctlcluster 12 main promote` made the second node writable and the recovery check changed to false. **The old primary was still writable too.** Fence it before promotion to prevent divergent writes. Verify replay position and possible data loss before redirecting clients.

I could not find `pg_rewind` on the machine, so I used a fresh base backup in the opposite direction. That was when the missing connection settings surfaced. I fixed `pg_hba.conf` and `listen_addresses` on the new primary and restarted it. The next time I would check both hosts’ configuration before promotion and verify streaming again after rejoining.
