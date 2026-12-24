# Running our own Kafka Connect workers against Confluent Cloud

In 2019 we had managed Kafka brokers, but our Confluent Cloud setup didn't offer managed Connect. We could still use those brokers. We ran the Java processes that loaded connector plugins and executed tasks in our Kubernetes cluster. I recovered this setup from a backup, so I don't know the original month.

## What survived a pod restart?

The deployment had one replica but ran Connect in distributed mode. That choice matters even with one worker. Connector configurations, source offsets and status lived in three Kafka topics. A replacement worker with the same configuration and plugins could pick up the work. A single replica still meant downtime during replacement.

Here is a condensed reconstruction of the worker properties. The hostnames and credentials are placeholders. Supply real values through a protected configuration file at deployment time. The broker and Schema Registry use separate credentials.

```properties
bootstrap.servers=broker.example.invalid:9092
group.id=demo-connect
config.storage.topic=demo-connect-configs
offset.storage.topic=demo-connect-offsets
status.storage.topic=demo-connect-status
config.storage.replication.factor=3
offset.storage.replication.factor=3
status.storage.replication.factor=3

security.protocol=SASL_SSL
sasl.mechanism=PLAIN
sasl.jaas.config=org.apache.kafka.common.security.plain.PlainLoginModule required username="KAFKA_KEY" password="KAFKA_SECRET";

producer.security.protocol=SASL_SSL
producer.sasl.mechanism=PLAIN
producer.sasl.jaas.config=org.apache.kafka.common.security.plain.PlainLoginModule required username="KAFKA_KEY" password="KAFKA_SECRET";

consumer.security.protocol=SASL_SSL
consumer.sasl.mechanism=PLAIN
consumer.sasl.jaas.config=org.apache.kafka.common.security.plain.PlainLoginModule required username="KAFKA_KEY" password="KAFKA_SECRET";

key.converter=org.apache.kafka.connect.json.JsonConverter
key.converter.schemas.enable=true
value.converter=io.confluent.connect.avro.AvroConverter
value.converter.schema.registry.url=https://registry.example.invalid
value.converter.basic.auth.credentials.source=USER_INFO
value.converter.basic.auth.user.info=REGISTRY_KEY:REGISTRY_SECRET
rest.port=8083
```

Why repeat the login three times? The worker joins its group and accesses the internal topics. A source task creates a producer that writes to a destination topic. A sink task creates a consumer that reads from a source topic. A worker can start successfully while one of those other clients fails authentication or lacks access to a data topic. Check the task error before changing the worker credentials.

Workers in one cluster share the group and all three topic names. Give an independent deployment its own set. If provisioning the topics separately, use compaction and exactly one partition for the configuration topic. We used replication factor three. Check what the broker service supports.

The key converter expected JSON with a schema and payload. A plain string key needs a different converter. The Avro value converter also has to be installed on every worker and able to reach the registry.

## Which address should a worker advertise?

The Kubernetes Service gave callers one stable address. Workers also needed to reach a specific peer when forwarding a REST request to the leader. The manifest used the downward API to advertise the pod's own IP. This fragment assumes an image that maps Confluent environment variables to properties.

```yaml
env:
  - name: CONNECT_REST_ADVERTISED_HOST_NAME
    valueFrom:
      fieldRef:
        fieldPath: status.podIP
  - name: CONNECT_REST_PORT
    value: "8083"
readinessProbe:
  httpGet:
    path: /
    port: 8083
```

One archived manifest spelled the port variable `CONNECT_REST_POST`. I corrected it above. Port 8083 is also the default, so observing a response there wouldn't prove the variable worked.

## Check the worker, then the task

Keep the administrative API private. With a port forward to the worker, these read-only calls separate three questions.

```sh
curl -fsS http://localhost:8083/
curl -fsS http://localhost:8083/connector-plugins
curl -fsS http://localhost:8083/connectors/demo/status
```

The first checks the REST listener. The second tells you which plugins that worker loaded. Replace `demo` with a configured connector and inspect every entry in `tasks` in the third response. A running connector can have a failed task. For a source, I'd then change one test record and check the destination topic. For a sink, I'd follow a known record to the destination system. The readiness probe alone answers neither question.
