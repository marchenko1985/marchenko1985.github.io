# Teaching Elasticsearch a new rescorer in Java

I was used to sending queries to Elasticsearch. The fun part of this experiment was getting it to understand a new piece of the search request and run my own Java code inside the search engine.

I started from Elastic's example rescore plugin in 2020. To make it obvious when my code ran, I picked two documents by ID and gave them unmistakable scores. The whole test fits in six documents.

## Give the plugin a name in the search API

The plugin extended `Plugin` and implemented `SearchPlugin`. Here is the registration from the example, shortened to the rescorer.

```java
@Override
public List<RescorerSpec<?>> getRescorers() {
    return singletonList(new RescorerSpec<>(
        ExampleRescoreBuilder.NAME,
        ExampleRescoreBuilder::new,
        ExampleRescoreBuilder::fromXContent
    ));
}
```

The name was `myrescorer`. The last argument parses the JSON object below. The constructor reference reads the builder from Elasticsearch's binary transport. If I add a parameter, I have to handle both representations. For example, the builder wrote `out.writeFloat(factor)` and read `factor = in.readFloat()` in the corresponding position.

I also registered a query called `mydummy` through `getQueries()`. It delegated to Lucene's match-all query. That was a separate experiment. An ordinary term query is enough to exercise the rescorer.

## Make the second pass visible

The builder passed the factor into a rescore context. Here is the essential loop, adapted from the old Lucene API and reduced to the numeric IDs in the test.

```java
ScoreDoc[] hits = topDocs.scoreDocs;
int end = Math.min(hits.length, rescoreContext.getWindowSize());
for (int i = 0; i < end; i++) {
    ScoreDoc hit = hits[i];
    hit.score *= context.factor;

    Document doc = searcher.doc(hit.doc);
    BytesRef bytes = doc.getField("_id").binaryValue();
    byte[] value = Arrays.copyOfRange(bytes.bytes, bytes.offset,
                                      bytes.offset + bytes.length);
    String id = Uid.decodeId(value);
    if ("4".equals(id)) hit.score = 10f;
    if ("6".equals(id)) hit.score = 5f;
}
Arrays.sort(hits, (a, b) -> {
    int byScore = Float.compare(b.score, a.score);
    return byScore != 0 ? byScore : Integer.compare(a.doc, b.doc);
});
```

The trap is that `hit.doc` is a Lucene document number local to the reader. It can change after a merge. The test depended on the Elasticsearch `_id`, so the code loaded the stored document and decoded that field. The original passed the whole backing array. This version respects the byte slice.

## Repeat the REST test

On a disposable cluster with the plugin installed, create a fresh index with one primary shard. This fixture reproduces the two groups from the archived YAML test.

```http
PUT rescore-demo
{"settings":{"number_of_shards":1},"mappings":{"properties":{"test":{"type":"integer"}}}}

POST rescore-demo/_bulk?refresh=true
{"index":{"_id":"1"}}
{"test":1}
{"index":{"_id":"2"}}
{"test":1}
{"index":{"_id":"3"}}
{"test":1}
{"index":{"_id":"4"}}
{"test":2}
{"index":{"_id":"5"}}
{"test":2}
{"index":{"_id":"6"}}
{"test":2}

GET rescore-demo/_search
{
  "size": 2,
  "query": { "term": { "test": 2 } },
  "rescore": { "window_size": 3, "myrescorer": { "factor": 1 } }
}
```

The archived assertions expect ID 4 with score 10 followed by ID 6 with score 5. Change the term to 1 and the overrides disappear. The original test expected IDs 1 and 2 with score 1 each. The exact order of ties depends on internal document numbers.

Why ask for two hits but rescore three? The window selects candidates per shard. A document outside that window can't earn the bonus. With only one candidate, even the best second-pass rule can miss ID 6.

## What I would change before using this for real

Loading a stored document for every candidate was an easy way to prove the hook worked. For a real ranking feature I'd use a dedicated field with doc values and measure the cost at several window sizes. I'd also fix `explain()`. The sample reported the factor even when the code replaced the score entirely.

This was a source experiment based on the [Elasticsearch rescore example](https://github.com/elastic/elasticsearch/tree/main/plugins/examples/rescore). The archive contained the Java and tests, without a complete Elasticsearch build tree or a test run log. For a fresh attempt, start with the plugin example from the exact server release and port the scoring rule and fixture together.
