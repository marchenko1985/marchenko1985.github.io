# Which family of Redis keys is using the memory?

A list of the ten largest keys can miss the expensive part of a cache. A million small session entries might outweigh every large object on the list. I want to group keys by what creates them and check how many have no expiry.

An old Ruby tool I saved, `redis-audit`, sampled keys with `RANDOMKEY`, removed digits from names and looked for common prefixes. It read the serialized length from `DEBUG OBJECT`. That measures a different thing from the RAM allocated to a key. For a fresh check I'd use `MEMORY USAGE` and make the grouping rules explicit.

## Sample without printing key names

This Python example uses redis-py and a standalone Redis instance on localhost. Change the two patterns to match the application's naming conventions. Unrecognized keys stay in one anonymous bucket.

```python
import re
from collections import Counter
from redis import Redis

db = Redis(host="127.0.0.1", port=6379)
patterns = {
    "session": rb"session:[^:]+",
    "cart items": rb"cart:[0-9]+:items",
}
counts, sizes, persistent = Counter(), Counter(), Counter()
seen = set()

for _ in range(1000):
    key = db.randomkey()
    if key is None:
        break
    if key in seen:
        continue
    seen.add(key)
    pipe = db.pipeline(transaction=False)
    pipe.memory_usage(key)
    pipe.ttl(key)
    size, ttl = pipe.execute()
    if size is None or ttl == -2:
        continue
    family = next((name for name, pattern in patterns.items()
                   if re.fullmatch(pattern, key)), "other")
    counts[family] += 1
    sizes[family] += size
    persistent[family] += int(ttl == -1)

print("family | keys | sampled bytes | mean bytes | no expiry")
for name, total in sizes.most_common():
    print(name, counts[name], total, total // counts[name],
          persistent[name], sep=" | ")
```

## Read the sample

For a quick check, create two sessions in an empty test database, one with an expiry and one without, and a cart.

```redis
SET session:abc active EX 600
SET session:def active
SADD cart:42:items book pencil
```

Once all three keys have been drawn, the session row should show two keys and one without expiry. The cart has two members but contributes one key. Check the intended lifetime before treating a missing expiry as a bug.

A thousand draws can repeat keys. The totals describe distinct keys observed in this run. A rare giant key may never appear, and Redis itself samples nested data structures when estimating their size. I would repeat the sample, investigate families that consistently dominate and use a paced `SCAN` for a closer count. On a busy server, budget for the round trips and changing data. Neither approach gives a point-in-time snapshot.

In my Redis 6.2.14 test the two sessions together used 144 bytes, while the one cart used 288 bytes. That reversal is why I keep counts and bytes side by side. Expect different numbers with different Redis versions and encodings.
