# Scrape Kafka, ZooKeeper and Schema Registry with the Prometheus JMX exporter

I wanted to see which metrics were useful on a single development broker. The JVM agent exposes selected JMX beans over HTTP. One instance per process meant I could tell which service a failed scrape belonged to.

I used Confluent Community 7.0.1, [JMX Exporter](https://github.com/prometheus/jmx_exporter) 0.16.1 and [Confluent’s example rules](https://github.com/confluentinc/jmx-monitoring-stacks/tree/6.1.0-post/shared-assets). The same approach applied to the REST proxy. My old startup commands swapped the last two rule filenames. Match each rules file to the process it inspects.

| Process | Port | Rules |
| --- | ---: | --- |
| ZooKeeper | 9101 | `zookeeper.yml` |
| Broker | 9102 | `kafka_broker.yml` |
| Schema Registry | 9103 | `confluent_schemaregistry.yml` |
| REST Proxy | 9104 | `confluent_rest.yml` |

```bash
base=/opt/confluent-7.0.1
jar=$base/share/java/prometheus/jmx_prometheus_javaagent-0.16.1.jar
EXTRA_ARGS="-javaagent:$jar=9102:/etc/confluent/kafka_broker.yml"   "$base/bin/kafka-server-start" "$base/etc/kafka/server.properties"
```

The launcher variable depends on the service. The old REST proxy script used `KAFKAREST_OPTS`. Verify the JVM arguments and keep metrics ports on a trusted network. After startup I created a topic, produced messages and started a consumer so the metrics had activity. Check `curl -fsS http://localhost:9102/metrics` from the broker.

## What the sample showed

In the [recorded metric excerpts](samples.txt) I saw one active controller, zero offline partitions, two topics and 51 partitions. Include internal topics when interpreting those counts. ZooKeeper reported a 512 MiB maximum heap, whereas Kafka reported 1 GiB. Heap usage, non-heap usage and resident memory answer different questions.

- For JVM cost, compare `rate(process_cpu_seconds_total[5m])` with `sum without(gc) (rate(jvm_gc_collection_seconds_sum[5m]))`. Both express seconds per second. The first can exceed one on a multicore host.
- For broker health, look at offline and under-replicated partitions, request latency, byte rates and request queue time. A single broker cannot demonstrate replica failover.
- For Schema Registry, watch the `_schemas` consumer and producer errors. Use `rate(kafka_producer_producer_metrics_record_error_total{job="schema"}[5m])` for errors per second. Read `connection_count` directly because it is a current count.
- For REST, compare requests, HTTP error rates and the Jetty queue. Avoid keeping every per-endpoint series by default.

I trimmed the ZooKeeper rules to the following. The hard-coded server ID was specific to this test.

```yaml
---
lowercaseOutputName: true
lowercaseOutputLabelNames: true
rules:
  - pattern: "org.apache.ZooKeeperService<name0=(.+), name1=InMemoryDataTree><>(WatchCount|NodeCount): (\\d+)"
    name: zookeeper_inmemorydatatree_$2
    type: GAUGE
    labels:
      server_name: $1
      server_id: '1'
  - pattern: 'org.apache.ZooKeeperService<name0=(.+)><>(.+): (.+)'
    name: zookeeper_$2
    type: GAUGE
```

See [host metrics on the same VM](../node-exporter-metrics/README.md) for the operating system side.
