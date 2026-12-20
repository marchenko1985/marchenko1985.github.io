# Choose node_exporter collectors for a single Kafka VM

I was monitoring a Linux VM running Kafka, ZooKeeper, Schema Registry and REST Proxy directly under systemd. I wanted to separate host pressure from [JVM activity](../kafka-prometheus/README.md). I used [node_exporter](https://github.com/prometheus/node_exporter/releases) 1.3.1 with an explicit collector list.

Start as a dedicated unprivileged account. Check `node_exporter --help` for flag names in the installed release. This reduced example assumes a local Prometheus scraper.

```bash
node_exporter --web.listen-address=127.0.0.1:9100 \
  --collector.disable-defaults \
  --collector.cpu --collector.loadavg --collector.stat \
  --collector.meminfo --collector.pressure \
  --collector.filesystem --collector.diskstats --collector.filefd \
  --collector.netdev --collector.netdev.device-include='ens160' \
  --collector.processes --collector.systemd \
  --collector.systemd.unit-include='(ssh|zookeeper|kafka|schema-registry|kafka-rest)\.service'
```

Replace `ens160` and the unit names with the actual ones. Inspect `/metrics` and `node_scrape_collector_success` before removing defaults permanently. A missing series may mean the kernel lacks support or the account cannot query systemd.

## Queries I would start with

```promql
100 * (1 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])))
```

This counts time outside idle, including I/O wait. Compare with `node_load1`, `node_procs_blocked` and the rate of `node_pressure_cpu_waiting_seconds_total`. Load includes some tasks stalled on I/O. A high load alone does not prove CPU saturation.

```promql
100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)
```

Available memory accounts for reclaimable cache. The pressure counters tell you whether work actually stalled. In my snapshot CPU waiting totaled 5,063.65 seconds and I/O stalled totaled 586.54 seconds. Those numbers accumulate over uptime. Plot `rate(node_pressure_io_stalled_seconds_total[5m])` to see recent periods where no task could make progress due to I/O.

| Check | Signals |
| --- | --- |
| Disk capacity | Compare `node_filesystem_avail_bytes` with `node_filesystem_size_bytes` by mount. Filter pseudo-filesystems. |
| Disk traffic | Rate of `node_disk_read_bytes_total` and `node_disk_written_bytes_total`. Avoid summing a disk and its partitions. |
| File handles | Compare `node_filefd_allocated` and `node_filefd_maximum`. Check the process limit separately. |
| Network | Receive and transmit byte counters per interface. Check drops and errors too. |
| Process state | `node_processes_state{state="Z"}` counts zombies. The separate thread series explains why sleeping thread totals can be much higher. |
| Service state | `node_systemd_unit_state{name="zookeeper.service",state="active"}` should equal one. Check missing scrapes separately. |

I also looked at OS identity and login sessions. Those collectors are optional for a service dashboard. A restricted unit filter reduces series without losing the application state I cared about.
