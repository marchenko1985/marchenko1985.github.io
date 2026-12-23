# Which vacancy should we show next?

When I was trying to build recommendations in 2017, one of my experiments used [Redis sorted sets](/redis-recommendations/). I found the rest of the experiments years later. Several of them could have powered the same little strip of five vacancies beneath a job description. They disagreed about what should go in it.

Imagine someone opens a PostgreSQL administrator vacancy. We could show another job with nearly identical wording, a database reliability job popular with the same applicants, or a job related to the other four vacancies this person just viewed. Each answer needs different data.

I didn't save a common evaluation or click-through results. What survived was enough to reconstruct how the candidates were selected and where each approach could go wrong.

## One vacancy and no history

The smallest server fetched the vacancy by ID, took its description and passed that text to Elasticsearch. The old query used `like_text`. Here is the equivalent shape using `like`, with a synthetic description and an explicit exclusion for the source document.

```http
POST vacancies/_search
{
  "size": 5,
  "query": {
    "bool": {
      "must": [{
        "more_like_this": {
          "fields": ["vacancyName", "description"],
          "like": "PostgreSQL operations. PostgreSQL backups. PostgreSQL replication.",
          "min_term_freq": 3,
          "max_query_terms": 12
        }
      }],
      "must_not": [{ "ids": { "values": ["42"] } }]
    }
  }
}
```

The original threshold of three applies to the input text. In this tiny example only PostgreSQL occurs three times. A short title could yield no terms at all. On a small test index also check `min_doc_freq`, which controls how many indexed documents must contain the term. I would inspect those two thresholds before debugging the ranking. Repeated boilerplate can pass the first threshold more easily than a skill mentioned once.

## Five recent views and no login

Two browser demos used the `VIEWED` map of vacancy IDs to timestamps in local storage. The more useful version showed the intermediate lists on screen. You could see exactly which earlier view had introduced a bad suggestion.

There was a subtle difference between versions. One truncated the history before filtering. The other used five recent views to fetch candidates but kept the **whole** history for exclusion. Otherwise the sixth most recent vacancy could immediately come back as a recommendation.

Here is a reconstruction of the second approach. I kept the first occurrence of each candidate to make the example reproducible. The demo shuffled the merged list before taking five.

```js
async function suggest(viewed, similar) {
  const ids = Object.keys(viewed).sort((a, b) => viewed[b] - viewed[a]);
  const seen = new Set(ids);
  const lists = await Promise.all(ids.slice(0, 5).map(similar));
  const candidates = new Map();
  for (const item of lists.flat()) {
    const id = String(item.id);
    if (seen.has(id) || candidates.has(id)) continue;
    candidates.set(id, item);
  }
  return [...candidates.values()].slice(0, 5);
}
```

The callback takes a vacancy ID and returns a list of similar vacancies. The browser called an existing endpoint. Nothing in the saved page establishes which algorithm ran behind it. Converting IDs to strings matters because JSON object keys are strings even when the returned vacancies have numeric IDs.

Deduplication throws away a potentially useful signal. If four independent lists contain the same job, I'd keep the four source IDs alongside it and try ranking by the number of lists that nominated it.

## What distinguishes this audience?

The next Elasticsearch experiment changed the unit of indexing. Each document represented a person with an array of distinct liked item IDs. That makes the question “What else do people who liked 42 disproportionately like?” a single aggregation.

```http
POST preferences/_search
{
  "size": 0,
  "query": { "term": { "liked": 42 } },
  "aggs": {
    "related": {
      "significant_terms": {
        "field": "liked",
        "min_doc_count": 1
      }
    }
  }
}
```

Map `liked` as a numeric field, for example `long`. Read `aggregations.related.buckets` and discard 42 and anything the current viewer has already seen. The seed itself is guaranteed to occur in every selected document.

Suppose 10 of 100 people liked 42. Here are two possible candidates.

| Candidate | Among the 10 | Among all 100 | Relative frequency |
|---|---:|---:|---:|
| A | 8 | 80 | 0.8 / 0.8 = 1 |
| B | 4 | 5 | 0.4 / 0.05 = 8 |

A wins on raw count. B is eight times as common in this audience as in the population. Those ratios illustrate the distinction. Elasticsearch's default significance score also considers the absolute difference in frequencies. A minimum count of one made the tiny demo easy to explore but lets a single coincidence through.

### A bug waiting for the 21st like

The server appended a new ID and called `liked.unshift()` in a loop while the array had more than 20 entries. With no arguments that method changes nothing. The loop can never finish. Here is a bounded replacement preserving the original decision to ignore repeat likes.

```js
function remember(liked, id) {
  if (liked.includes(id)) return liked;
  return [...liked, id].slice(-20);
}
```

This retains the last 20 distinct additions. A repeated like doesn't refresh its position. Two simultaneous read-modify-write requests could still lose an update. The aggregation also now describes a rolling history, so old associations disappear.

## Count the paths explicitly

The SQL Server Graph demo used the same beer example as the Redis experiment. One person can like several items. Start with beer, walk backwards to the people who liked it and then forwards to their other items.

This adaptation of the original query excludes the seed and counts each person once even if the application inserted duplicate edges.

```sql
SELECT TOP (10) candidate.id, COUNT(DISTINCT u.id) AS people
FROM [item] AS seed, [user] AS u, [item] AS candidate,
     likes AS firstLike, likes AS otherLike
WHERE seed.id = 'beer'
  AND candidate.id <> seed.id
  AND MATCH(seed<-(firstLike)-u-(otherLike)->candidate)
GROUP BY candidate.id
ORDER BY people DESC, candidate.id;
```

The companion .NET controller looked up both nodes by application ID and inserted a scored edge. The query above ignores that score. If a one-star rating is also an edge, it counts as support. For explicit ratings I would filter **both** edges or use the rating differences from the Redis experiment. The [MovieLens graph example](/sql-server-graph-movielens/) shows how to retrieve both scores.

With one edge per like and the same population, this query counts the foreground column in the table above. To distinguish A from B the way the significance query does, we also need the background population.

## How many votes does one neighbor get?

My C# Cosmos DB sample stopped after constructing a client. A separate Node.js service had the actual Gremlin query. It created user and item vertices and connected each user to the items they liked. That made it possible to start from a person instead of a single item.

Here is a self-contained replay in the Gremlin Console with TinkerGraph 3.7.3. I used synthetic likes, changed the historical `decr` spelling to `desc` and grouped by item ID so the output is easy to read.

```groovy
graph = TinkerGraph.open()
g = graph.traversal()
likes = [mac:['beer','coffee'], michael:['beer','coffee','tea'], maria:['beer','cocoa']]
items = [:]
likes.each { name, choices ->
    def user = graph.addVertex(T.label, 'user', T.id, name)
    choices.each { item ->
        if (!items[item]) items[item] = graph.addVertex(T.label, 'item', T.id, item)
        user.addEdge('likes', items[item])
    }
}
counts = g.V('mac').as('me').
    out('likes').aggregate('self').
    in('likes').where(neq('me')).
    out('likes').where(without('self')).
    groupCount().by(id()).order(local).by(values, desc).next()
println counts
assert counts == [tea:2L, cocoa:1L]
```

The result surprised me at first. Only Michael liked tea. How did tea get two votes?

1. Starting at Mac, `aggregate('self')` remembers both beer and coffee so neither can appear in the result.
2. Walking backwards from beer reaches Michael and Maria after excluding Mac. Walking backwards from coffee reaches Michael again.
3. Walking forwards from those three visits finds tea twice and cocoa once after filtering out Mac's own items.

Try inserting `dedup()` immediately after `where(neq('me'))`. Now each neighbor votes once, giving tea and cocoa one vote each. Deduplicating the final items instead would erase the difference between a job liked by one neighbor and a job liked by fifty.

This explains the difference from the SQL query above. The Gremlin version implicitly weights each neighbor by the number of shared likes. A duplicate edge can inflate that weight, so enforce one like per user and item. I checked the traversal locally. The archive doesn't establish the cost of running it across Cosmos DB partitions.

## Delegate the calculation

The Ruby experiment used Sinatra, Redis and the Predictor gem. The interesting part of the old API was how little code separated recording an interaction from asking for predictions.

```ruby
class CourseRecommender
  include Predictor::Base
  input_matrix :users
end

recommender = CourseRecommender.new
recommender.add_to_matrix!(:users, user_id, item_id)
recommender.predictions_for(user_id, matrix_label: :users, limit: 10)
```

These calls came from separate handlers after configuring Redis. The event carried no rating. Before comparing it with the hand-written Redis version, I would decide whether a view, a save and an application really deserve equal weight.

A separate [SQL Server experiment with 20 recommendation slots](/sql-recommendation-quotas/) split the list by job category and city. It shows how a user can get recommendations for a combination they never chose.

### Use Google Analytics as a product recommender

On a shop I tried answering “what else should we show this visitor?” with data we were already collecting. Universal Analytics had a related-products report. Google computed the associations across shoppers. The browser supplied the personal part by remembering which products this visitor had opened.

Here is the PHP query with a placeholder for the reporting view. The old Universal Analytics API has since been retired.

```php
$data = $service->data_ga->get(
    'ga:' . $viewId, '7daysAgo', 'today', 'ga:correlationScore',
    [
        'dimensions' => 'ga:queryProductId,ga:relatedProductId',
        'filters' => 'ga:queryProductId==' . $id
    ]
);
```

The PHP endpoint returned raw rows like `["A", "B", "0.8"]` (illustrative values). The storefront called a separate `/related` route for each product and read `row.item`. I couldn't verify what that route did with the scores. To connect the two examples directly, take the second column as the candidate ID.

The widget kept up to ten distinct product IDs in local storage. Revisiting an item left it in its original position. It appended the current ID again when making requests, merged the lists in request order with `Promise.all`, then fetched the catalog details once per distinct candidate in a single batch.

Here's how I'd reconstruct the merge using raw report rows. I'd remove duplicate and empty inputs before fetching and enable the seen-item filter that was commented out in the demo.

```js
async function suggest(history, current, report) {
  const seen = new Set([...history, current].filter(Boolean))
  const lists = await Promise.all([...seen].map(id => report(id)))
  const candidates = new Set()
  for (const [, id] of lists.flat()) {
    if (id && !seen.has(id)) candidates.add(id)
  }
  return [...candidates]
}
```

Suppose the visitor opened A and then B. A suggests B and C, while B suggests C and D. The result is C and D. C appears once even though two products suggested it. Its position comes from the first list that mentioned it. If we want agreement across lists to count, we need to count distinct source products before discarding duplicates.

## Which vacancies match both the city and the keyword?

An Apache Beam notebook tried another way to make that same trade-off. It produced two lists per user. One contained vacancies in cities from the user's history. The other contained vacancies sharing a keyword with that history. A vacancy had to be on both lists.

Here's a synthetic example. Suppose I looked at PostgreSQL jobs in Kyiv and Python jobs in Lviv. Which new jobs qualify?

| Vacancy | Matches a city | Matches a keyword | Keep |
|---|---|---|---|
| 31 · Python in Kyiv | Yes | Yes | Yes |
| 32 · Java in Lviv | Yes | No | No |
| 33 · PostgreSQL in Odesa | No | Yes | No |

The surprising result is 31. I never looked at Python in Kyiv. The two pieces of evidence came from different vacancies.

### Change the join key twice

1. Group the interaction records and vacancy attributes by vacancy ID with `CoGroupByKey`. A posting with two interested users and three keywords gives six user–keyword pairs. Skip groups missing either side.
2. Reverse those pairs to get `(keyword, user)`. Group them with `(keyword, vacancy)` from the catalog. Emit a `(user, vacancy)` pair for every match. Repeat for cities.
3. Group the two streams by user and intersect the vacancy IDs. Here is a reconstruction of the final step with named inputs and sorted output for testing.

```python
def intersect(item):
    user, matches = item
    return user, sorted(set(matches["city"]).intersection(matches["keyword"]))

assert intersect(("u", {"city": [31, 32], "keyword": [31, 31, 33]})) == ("u", [31])
assert intersect(("v", {"city": [32], "keyword": []})) == ("v", [])

def candidates(by_city, by_keyword):
    import apache_beam as beam
    return (
        {"city": by_city, "keyword": by_keyword}
        | "Group candidates by user" >> beam.CoGroupByKey()
        | "Require both signals" >> beam.Map(intersect)
    )
```

Vacancy 31 gets one slot even if several keywords found it. The intersection throws away match counts, so it gives us no ranking. Sorting by ID just makes the example repeatable.

If crossing cities and keywords is undesirable, preserve the original pairing. Emit `((city, keyword), user)` from each historical vacancy and join it with `((city, keyword), vacancy)` from the catalog. Now 31 drops out. I'd test that change against the five-slot goal below. Stricter matching might leave the strip empty.

## How I would compare them now

Replay visits in time order. At each point, hide the next distinct vacancy the visitor saved or applied for. Build the audience counts using only earlier events, remove expired and already viewed jobs, and ask each method for five suggestions. Include a baseline of five popular eligible vacancies.

Record both how often the held-out job appears and how often the method can fill all five slots. Split first visits from returning visitors. A new vacancy with a good description can participate in text search immediately. It needs other people's interactions before the audience-based approaches have anything to say about it.
