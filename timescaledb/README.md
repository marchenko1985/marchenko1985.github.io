# TimescaleDB experiments with compression, write durability and upgrades

I wanted to know how much space time-series compression saved and what limited the write rate. The 2020 tests used TimescaleDB 1.x, PostgreSQL 11 and 12, and disposable Docker data directories. The SQL below uses the APIs available then.

## One million sensor readings

I created the `timescaledb` extension in the tutorial database and used one reading per minute. Here is a compact version of the data generator.

```sql
CREATE EXTENSION IF NOT EXISTS timescaledb;
CREATE TABLE conditions (
    time timestamptz NOT NULL,
    location text NOT NULL,
    temperature double precision,
    humidity double precision
);
SELECT create_hypertable('conditions', 'time');

INSERT INTO conditions
SELECT now() - interval '1 minute' * (1000000 - i),
       (ARRAY['office', 'home', 'garage'])[floor(random() * 3)::int + 1],
       floor(random() * 100) + 1,
       floor(random() * 100) + 1
FROM generate_series(1, 1000000) AS s(i);
```

Location had only three values, so I used it to group rows for compression. I left the newest seven days writable.

```sql
ALTER TABLE conditions SET (
    timescaledb.compress,
    timescaledb.compress_segmentby = 'location'
);
SELECT add_compress_chunks_policy('conditions', INTERVAL '7 days');
SELECT chunk_name, compression_status, uncompressed_total_bytes, compressed_total_bytes
FROM timescaledb_information.compressed_chunk_stats;
```

After the background job ran, 98 of 100 chunks were expected to be eligible in this sample. The size comparison depends on what you measure.

| Measurement | Before | After |
| --- | ---: | ---: |
| Hypertable including chunks | 102 MB | 17 MB |
| Database | 112 MB | 29 MB |
| Disk usage | 305 MB | 222 MB |

The parent table alone reported just 16 KB. The chunks held the data. My “four times smaller” observation refers to the database. The hypertable alone shrank sixfold.

A separate retention experiment used `show_chunks('conditions', older_than => INTERVAL '24 hours')` to preview old chunks before scheduling removal. A one-day retention policy on this same table would remove old chunks before the seven-day compression policy could process them.

## Write throughput

I used one statement per transaction in `bench.sql`.

```sql
INSERT INTO conditions VALUES (
    now(), (ARRAY['office','home','garage'])[floor(random()*3)::int+1],
    floor(random()*100)+1, floor(random()*100)+1
);
```

```bash
pgbench -U postgres -c 10 -j 2 -T 60 -P 2 -n -f bench.sql tutorial
```

I saw about 7,000 transactions per second with `synchronous_commit` on and 39,000 with it off. Turning it off lets PostgreSQL acknowledge a commit before the WAL record is durable. A crash can lose recent acknowledged readings. Whether that trade is acceptable depends on the cost of replaying the input.

The saved output is from a **10-second** run, despite the 60-second command above. It shows 72,755 transactions, 7,272 TPS including connection setup and 1.371 ms average latency. I have no matching raw output for the faster run.

## Moving a data directory

The image ran `timescaledb-tune` on first initialization and skipped it when reusing an existing directory. The recommendations I recorded assumed 5.81 GB of available memory and four CPUs. Check `SHOW shared_buffers`, `SHOW synchronous_commit` and `SHOW max_locks_per_transaction` after moving to another host. A query touching many chunks and indexes can need many locks.

For the physical backup test I inserted three rows into a separate table and ran `pg_basebackup --pgdata=/backup --format=tar --gzip --username=postgres`. I restored `base.tar.gz` into an empty directory and `pg_wal.tar.gz` under its `pg_wal`, then checked those rows using a compatible server and extension. Keep the source intact until a separate restore has been verified.

I tried two different upgrades.

- **TimescaleDB 1.5.1 to 1.6.1 on PostgreSQL 11.** I kept the volume, updated the extension with `ALTER EXTENSION timescaledb UPDATE` and checked both the 1,000 sample rows and an hourly continuous aggregate.
- **TimescaleDB 1.7.0 on PostgreSQL 12.2.** Reusing that PostgreSQL 11 directory failed with `FATAL: database files are incompatible with server`. An extension upgrade does not migrate the PostgreSQL storage format. Plan a supported major-version migration and check extension compatibility on both ends.

## Observing the test

Prometheus scraped the host, PostgreSQL and container metrics every 15 seconds. These loopback targets assume a shared host network.

```yaml
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: node_exporter
    static_configs:
      - targets:
          - localhost:9100
  - job_name: postgres_exporter
    static_configs:
      - targets:
          - localhost:9187
  - job_name: cadvisor_exporter
    static_configs:
      - targets:
          - localhost:8080
```

I used Grafana to view the metrics. Supply the exporter connection through private configuration and limit access to the metrics endpoints. `GRANT SELECT ON ALL TABLES IN SCHEMA public` covers existing tables. A reader also needs schema access and appropriate default privileges for future tables.
