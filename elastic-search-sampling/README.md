# Which Elasticsearch searches keep showing up while the cluster is busy?

During a CPU spike I wanted a quick answer to two questions. Which indices are involved, and are we running the same kind of query over and over with different parameters?

The little dashboard I called escpu sampled the Tasks API and grouped active searches by index names and query shape. A search that appears in many samples is worth investigating. It could be waiting on I/O, another node or a queue. **The API gives us elapsed time, not CPU usage per index.**

## Take a short sample

With an authorized monitoring client, inspect one response first.

```http
GET /_tasks?actions=indices:data/read/search&detailed=true&group_by=none
```

The action filter targets the main search tasks. Adding a wildcard can include shard-level work and change what counts as one search. The original script made three requests in a row, waited 50 ms and repeated. That's a lot of monitoring traffic for an already busy cluster. I'd start with ten snapshots a second apart.

[Save summarize.ts](summarize.ts) locally. This version takes one compact response per line on standard input. I used Node 24. Set ES_URL to the cluster base URL and use your usual curl authentication configuration.

```bash
set -o pipefail
for i in {1..10}; do
  curl -fsS "$ES_URL/_tasks?actions=indices:data/read/search&detailed=true&group_by=none" |
    jq -c . || break
  sleep 1
done | node summarize.ts
```

Check that the snapshot count is what you expected. The script fails on reported node or task failures. It counts descriptions it couldn't parse as skipped. The description is human-readable text and its format can change. Check a redacted sample if the skip count is high.

## Group the work, then count it twice

For this synthetic task description the useful parts are the index list and the JSON after `source[`.

```text
indices[orders-2025.05], search_type[QUERY_THEN_FETCH], source[{"term":{"shop":17}}]
```

The original replaced runs of digits in index names with zero, turned primitive values into their types and kept only the first element of each array. This groups shops 17 and 23 under `orders-0.0` and `{"term":{"shop":"number"}}`. Remove the digit replacement when the number identifies a particular tenant or shard of your application.

I changed the reconstruction to sort object keys and retain distinct shapes within each array. Otherwise a bool filter starting with a term clause could hide a later range clause. This still loses repetition, values and array order. Field names and index names survive, so keep the report private.

The original report averaged `running_time_in_nanos / 1_000_000` across observations. That's the average age of tasks when sampled. It can't tell us how long completed searches took.

For example, I sampled one synthetic task at ages 100 and 1,100 ms, then supplied a different task with the same shape at age 50 ms. The report gave three sightings, two distinct task identities and a maximum observed age of 1,100 ms. Counting sightings alone would make one stuck search look like repeated requests. Short searches can escape sampling entirely.

## Check the lead

When one shape dominates, I'd compare the same time window with node CPU, search thread-pool queues, hot threads and index search statistics. A multi-index task contributes one observation for its whole target list. To narrow it further, check shard slow logs or profile a representative query in a controlled environment. Sampling helps choose that query.
