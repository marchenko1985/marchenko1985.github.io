# Inspect a Kafka record before assuming it is Avro

A consumer kept restarting every few minutes. The unexpected producer was a .NET health check writing a plain-text ping to the same topic. Looking at the raw bytes explained why schema-based decoding failed.

The [Go debugger](main.go) reads one message from partition **0** without joining the application consumer group. Set `BROKER`, `TOPIC` and `OFFSET` to the failing record, and supply `BROKER_USERNAME`, `BROKER_PASSWORD`, `SCHEMA_URL` and `SCHEMA_CREDS` privately. Check the actual partition first. Offsets are local to each partition and compaction can leave gaps.

For the Confluent Avro framing used here, byte 0 is zero, bytes 1–4 are the big-endian schema ID, and the remaining bytes are the Avro payload. A zero prefix alone proves very little. The revised example stops on an unexpected offset, null or empty value, nonzero prefix or short header before looking up the schema under `<topic>-value`. The reader can block at the end of a partition.

Use a dedicated health-check topic. Keep debug output private because it includes raw and decoded values. [Original Go dependencies](dependencies.txt)
