# Expose Kafka JMX metrics to Prometheus and check the labels

I used `confluentinc/cp-kafka:7.9.0` as a single broker and controller. After creating topic1 I produced and consumed a few records to make sure I was debugging metrics rather than a failed broker.

Port 9101 was for JMX inspection with JConsole. The Prometheus endpoint was a Java agent listening on 9999. Mount `jmx.yml` and set `KAFKA_OPTS` in the broker. Check the exporter JAR path in the selected image.

```text
-javaagent:/usr/share/java/cp-base-new/jmx_prometheus_javaagent-0.18.0.jar=9999:/etc/kafka/jmx.yml
```

I first used `pattern: '.*'` to discover the available names. Then I narrowed the rules. This example keeps topic and partition as labels.

```yaml
rules:
  - pattern: 'kafka.controller<type=KafkaController, name=ActiveControllerCount><>Value'
    name: kafka_controller_active_controller_count
    type: GAUGE
  - pattern: 'kafka.log<type=Log, name=LogEndOffset, topic=(.+), partition=(.+)><>Value'
    name: kafka_log_end_offset
    labels:
      topic: "$1"
      partition: "$2"
    type: GAUGE
```

Inspect `/metrics` for the actual exported names and types. Match specific rules before a catch-all. JVM and process metrics can remain present. Use counters for cumulative message and byte counts, check the `_total` suffix and apply `rate` over an interval. Offsets and current size are gauges.

My partition-zero samples had end offsets 5 and 2, start offsets 0 and sizes 300 and 146 bytes. The end offset points past the last record. End minus start is an offset span, which can include gaps. Consumer lag also needs the consumer group’s committed offset.

Monitor the cluster’s active controller count, offline partitions and unclean leader elections. Keep management ports private. [Confluent monitoring reference](https://docs.confluent.io/platform/current/kafka/monitoring.html)
