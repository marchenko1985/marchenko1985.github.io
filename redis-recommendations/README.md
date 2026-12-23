# Can Redis recommend something I haven't tried?

In 2017 I was trying several ways to build recommendations. One question was how far I could get with Redis alone. If two people like the same things, what else has the second person rated highly that the first hasn't tried?

The useful trick in my old Node.js prototype was to store each rating twice. Redis could then answer both “What did I like?” and “Who else liked it?” with the same operation.

The prototype ended with an empty callback in `calcSimilarity`. I reconstructed the remaining steps below and tested them with synthetic ratings on standalone Redis 6.2.14. I have no measurements of how well the original idea worked for real users.

## Write one rating in both directions

Here is the transaction from the prototype in Redis commands. Use a fresh scratch database for the examples.

```redis
MULTI
ZADD user:mac:items 5 beer
ZADD item:beer:scores 5 mac
SADD users mac
EXEC
```

The score is the rating. The member is an item in the first sorted set and a user in the second. If Mac changes his mind, repeat the transaction with the new score. Redis updates the existing members. The plain set of users was for a batch job.

For a small test, add the remaining ratings in both directions. A dash means unrated.

| User | Beer | Coffee | Tea | Cocoa |
|---|---:|---:|---:|---:|
| mac | 5 | 3 | — | — |
| michael | 4 | 3 | 5 | — |
| maria | 3 | 5 | — | 5 |

```redis
ZADD user:mac:items 3 coffee
ZADD user:michael:items 4 beer 3 coffee 5 tea
ZADD user:maria:items 3 beer 5 coffee 5 cocoa
ZADD item:beer:scores 4 michael 3 maria
ZADD item:coffee:scores 3 mac 3 michael 5 maria
ZADD item:tea:scores 5 michael
ZADD item:cocoa:scores 5 maria
SADD users michael maria
```

## Find people worth comparing

```redis
ZREVRANGE user:mac:items 0 9
ZUNION 2 item:beer:scores item:coffee:scores
```

The first command returns up to ten items. Build the second command from those names, passing the actual number of keys. Skip the union for a new user with no ratings.

The union gives us Michael, Maria and Mac himself. Remove Mac in the application. Ignore the union scores. They sum each person's ratings, which would reward someone for giving everything five stars. Even someone who hated the beer qualifies for comparison.

## Subtract ratings only where both people voted

This was my favorite part of the original sketch. A weighted intersection does the subtraction for every shared item in one command.

```redis
ZINTER 2 user:mac:items user:michael:items WEIGHTS 1 -1 WITHSCORES
ZINTER 2 user:mac:items user:maria:items WEIGHTS 1 -1 WITHSCORES
```

Michael's differences are 0 for coffee and 1 for beer. Maria's are −2 for coffee and +2 for beer. Tea and cocoa disappear because Mac hasn't rated them.

The 2017 version used `ZUNIONSTORE` and `ZINTERSTORE`, read each temporary set with `ZRANGE`, then deleted it. The read-only commands above arrived in Redis 6.2 and avoid two jobs overwriting the same scratch key.

## Why summing the differences picks the wrong person

Maria's differences add up to zero. That would make her look like a perfect match even though she disagreed on both items. The old notes mentioned a square root but never implemented the formula. For this reconstruction I used root mean square distance and required two shared ratings.

```js
function similarity(differences) {
  if (differences.length < 2) return 0;
  const squares = differences.reduce((sum, d) => sum + d * d, 0);
  const distance = Math.sqrt(squares / differences.length);
  return 1 / (1 + distance);
}
```

Pass the numeric scores from the intersections. Michael gets about 0.586 and Maria gets 0.333. Larger is closer. The minimum overlap is a choice for this example. One matching rating is weak evidence, and two is still very little.

## Recommend one unseen item

Start with the closest neighbor. Subtract Mac's items from Michael's, keeping Michael's ratings.

```redis
ZDIFF 2 user:michael:items user:mac:items WITHSCORES
```

That leaves **tea, rated 5**. Reverse the keys and the answer is empty. In a larger result, sort the remaining items by descending rating and discard low scores before recommending anything.

For a useful sanity check, let Mac rate tea and repeat the difference. Tea should disappear, even if Mac gives it five stars.

```redis
MULTI
ZADD user:mac:items 5 tea
ZADD item:tea:scores 5 mac
EXEC
ZDIFF 2 user:michael:items user:mac:items WITHSCORES
```

The expensive part is a popular item. Ten seed items can still yield millions of candidates, each needing an intersection. I'd measure that count first and compare this approach with a simple popularity list on held-out ratings before adding more machinery. The multi-key commands also assume the keys live together. These key names won't generally share a Redis Cluster slot.
