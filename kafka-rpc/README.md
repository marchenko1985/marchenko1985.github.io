# How does a Kafka reply find the right HTTP request?

In August 2020 we were starting to use Kafka. One of my experiments was to make a worker add two numbers. I could have done the addition in the HTTP handler. The part I wanted to see was how to get the answer back to the caller once the work had gone through Kafka.

## Follow 2 + 2

This was the request in my demo. Express listened on port 3000 and the two Node.js processes used `node-rdkafka` to talk to a local broker on port 9092.

```sh
curl -H 'Content-Type: application/json' http://localhost:3000/ \
  -d '{"source":"input","destination":"output","payload":{"a":2,"b":2}}'
```

The worker knew the topic names in advance. Only the payload went into the first record's value. Here is the expected round trip with the actual key shortened to `K`.

| Where | Key | Value |
| --- | --- | --- |
| Express writes to `input` | K | `{"a":2,"b":2}` |
| Worker writes to `output` | K | `{"sum":4}` |
| Express finishes the original HTTP response | | `{"sum":4}` |

The worker never saw the HTTP connection. The only thing it had to carry over from the incoming record was its key.

## What stayed in Express

These are the relevant pieces of the original code, condensed. The map lived outside the route so that the HTTP handler and Kafka consumer could both reach it.

```js
const requests = new Map()

function submit(source, destination, payload, res) {
  const key = buildIdentifierFor(source, destination, payload)
  producer.produce(source, -1, Buffer.from(JSON.stringify(payload)), key)
  requests.set(key, res)
}

function onReply({ key, value }) {
  const id = key.toString()
  const res = requests.get(id)
  if (!res) return

  res.json(JSON.parse(value.toString()))
  requests.delete(id)
}
```

On the worker side, my `streamApp` helper created the two topics if necessary, subscribed to `input` with the group ID `input__output`, and ran a function on each decoded value. Its success path boiled down to this.

```js
function onRequest({ key, value }) {
  const { a, b } = JSON.parse(value.toString())
  const result = { sum: a + b }
  producer.produce('output', -1, Buffer.from(JSON.stringify(result)), key)
}
```

The original worker also had an `if (!a || !b)` guard that returned a null sum. That accidentally ruled out zero. For a replay I would check both numbers with `Number.isFinite`.

## Ask the same question twice

Reading the code again, I noticed that `buildIdentifierFor` hashed the JSON representation of the topic names and payload. Two identical requests get the same key. You can reproduce the problem without Kafka.

```js
const pending = new Map()
const id = JSON.stringify({ source: 'input', destination: 'output',
                            payload: { a: 2, b: 2 } })

pending.set(id, 'first caller')
pending.set(id, 'second caller')
console.log(pending.size, pending.get(id)) // 1 second caller
```

The first reply goes to the second caller. The handler deletes the entry and ignores the next reply. Both answers were 4, so checking only the arithmetic would miss the stranded caller. I would generate a fresh ID per call with `crypto.randomUUID()`, register it before publishing, and remove it on reply, delivery failure, timeout or client disconnect.

## Where I would look if the first call hangs

The demo published the request **before** starting the first reply consumer. That consumer used `auto.offset.reset=latest`. With no committed offset, a fast worker could write its reply before the consumer established its starting position. I would start the reply consumer first and wait until it has an assignment and a starting position before accepting requests.

There is a separate problem if I start a second Express process. Both consumers used the group ID `express`. Kafka can assign the reply partition to a process that has no entry for this call. A unique ID alone cannot fix that. One simple experiment would be to give each process its own consumer group so both see every reply and only the owner responds. That duplicates reads, but makes the distinction easy to see.

Those are things I would test on a replay. I have no record of hitting them in 2020. The part worth remembering is where the state lived. Kafka held the two records. Only one Express process held the open connection.
