# Inspect a Kafka record before assuming it is Avro

A consumer kept restarting every few minutes. The unexpected producer was a .NET health check writing a plain-text ping to the same topic. Looking at the raw bytes explained why schema-based decoding failed.

The [Go debugger](main.go) reads one message from partition **0** without joining the application consumer group. Set `BROKER`, `TOPIC` and `OFFSET` to the failing record, and supply `BROKER_USERNAME`, `BROKER_PASSWORD`, `SCHEMA_URL` and `SCHEMA_CREDS` privately. Check the actual partition first. Offsets are local to each partition and compaction can leave gaps.

For the Confluent Avro framing used here, byte 0 is zero, bytes 1–4 are the big-endian schema ID, and the remaining bytes are the Avro payload. A zero prefix alone proves very little. The revised example stops on an unexpected offset, null or empty value, nonzero prefix or short header before looking up the schema under `<topic>-value`. The reader can block at the end of a partition.

Use a dedicated health-check topic. Keep debug output private because it includes raw and decoded values. [Original Go dependencies](dependencies.txt)

## What produced those five bytes?

In July 2022 I tried both ends of this with Kafka REST Proxy and a Node.js consumer. The proxy accepted JSON over HTTP and serialized the key and value separately. The consumer received binary data. Looking for a JSON object at the start of the Kafka value would have been misleading.

Here is a synthetic request for the proxy's v2 API. Send it to POST /topics/greetings with Content-Type `application/vnd.kafka.avro.v2+json` on a test cluster configured for Schema Registry.

```json
{
  "key_schema": "\"string\"",
  "value_schema": "{\"type\":\"record\",\"name\":\"Greeting\",\"fields\":[{\"name\":\"message\",\"type\":\"string\"}]}",
  "records": [{"key":"one","value":{"message":"Hi"}}]
}
```

The two schemas are JSON **strings** inside the request. Check the returned offsets for per-record errors. If the response gives key_schema_id 17 and value_schema_id 42, the next request can reuse them in the same registry.

```json
{
  "key_schema_id": 17,
  "value_schema_id": 42,
  "records": [{"key":"two","value":{"message":"Hi"}}]
}
```

Those IDs are illustrative. For this second value the bytes would look like this.

```text
00 | 00 00 00 2a | 04 | 48 69
v0   schema 42     2    H  i
```

The string length is two UTF-8 bytes. Avro encodes that positive length as a zigzag variable-length integer, hence 04. The field name is absent. Reading the payload requires the writer schema identified in this record. Looking up the latest version of a subject can give a different layout, especially when replaying old offsets.

## Decode a record without a running broker

The first KafkaJS probe printed the ID with readInt32BE(1). The later node-rdkafka consumer delegated to a deserializer, which asked a registry wrapper for a compiled avsc type. The wrapper cached each ID for 24 hours. That matters when a batch contains thousands of records written with one schema.

This reconstruction also shares an in-flight lookup between simultaneous calls and removes failed lookups so the next record can retry. It assumes a known Avro topic using the classic Confluent prefix and self-contained record schemas. Run `npm install avsc@5.7.9` in a scratch directory, save the following as demo.cjs and run `node demo.cjs`.

```javascript
const avro = require('avsc')

function makeDecoder(load, now = Date.now) {
  const cache = new Map()
  const day = 24 * 60 * 60 * 1000

  return async function decode(value) {
    if (value === null) return { kind: 'null' }
    if (!Buffer.isBuffer(value) || value.length < 5 || value[0] !== 0)
      throw new Error('Expected a Confluent v0 header')

    const id = value.readUInt32BE(1)
    let entry = cache.get(id)
    if (!entry || now() - entry.at >= day) {
      const type = load(id).then(doc => {
        if ((doc.schemaType ?? 'AVRO') !== 'AVRO' || doc.references?.length)
          throw new Error('Expected a self-contained Avro schema')
        return avro.Type.forSchema(JSON.parse(doc.schema))
      })
      entry = { at: now(), type }
      cache.set(id, entry)
      type.catch(() => {
        if (cache.get(id) === entry) cache.delete(id)
      })
    }
    const type = await entry.type
    return { kind: 'record', id, data: type.fromBuffer(value.subarray(5)) }
  }
}
const schema = {
  type: 'record', name: 'Greeting',
  fields: [{ name: 'message', type: 'string' }]
}
let lookups = 0
const decode = makeDecoder(async id => {
  lookups++
  if (id !== 42) throw new Error('Unknown schema')
  return { schema: JSON.stringify(schema) }
})

const frame = Buffer.from('00 0000002a 04 4869'.replaceAll(' ', ''), 'hex')
Promise.all([decode(frame), decode(frame)]).then(([first]) => {
  console.log(first.id, first.data.message, lookups)
})
```

I got `42 Hi 1`. Both calls decoded the same value with one registry lookup. The example passes exactly the bytes after the header to fromBuffer. My original code used `type.decode(buffer, 5).value`, which discarded the returned offset. A truncated record could therefore look like a missing value. The reconstruction rejected both a truncated string and an extra trailing byte.

A Kafka null value may be a tombstone on a compacted topic. It is different from an empty buffer. A plain-text ping fails before any registry call. The zero prefix alone cannot distinguish Avro from other Confluent formats.

## Replace the fixture with a registry

For a local registry without authentication, replace the example's decode declaration and mock loader with this one. Configure authentication separately for a protected registry.

```javascript
const decode = makeDecoder(async id => {
  const response = await fetch('http://localhost:8081/schemas/ids/' + id,
                               { signal: AbortSignal.timeout(5000) })
  if (!response.ok) throw new Error('Schema lookup HTTP ' + response.status)
  return response.json()
})
```

The Node experiment used the ID endpoint directly. The Go debugger above also supplies a subject. Keep a separate cache for each registry context. The same integer can mean different things in two environments. The time limit refreshes entries on access and never removes unused IDs. Bound the cache if the set of schemas can grow indefinitely.

A separate experiment ran `toTypeScript(schema)` from @ovotech/avro-ts over an exported schema. Generated interfaces help callers after decoding. They cannot recover the writer schema from a binary record.

The archived data callback launched a promise per message. A slow first lookup can let a later record finish first. For ordered processing, await work in partition order and advance the committed offset only through successfully handled records. Test a registry outage separately from a malformed record. Retrying can fix the former. Retrying the same bytes forever recreates the restart loop that led me to inspect the record.
