# Which cached searches should a new vacancy invalidate?

A new full-time Java vacancy appears in Kyiv. Someone just searched for Java in Lviv. Someone else looked for full-time PHP jobs in Kyiv. Should either person lose their cached results?

My February 2023 .NET test expected **both** cache entries to disappear, along with the Java search in Kyiv. That was easy to implement and wasteful. The more interesting case is the search for *any* full-time job in Kyiv. The new vacancy belongs there even though that search never mentioned Java.

I was trying to keep frequently requested Elasticsearch results in Redis longer than a short TTL allowed. Two experiments came out of this. One indexed the **queries** so a change could find cached pages. The other indexed the **records** and ran the search in Redis itself. They answer opposite questions.

## Reproduce the original test

The C# prototype used StackExchange.Redis. It stored serialized results with `StringSet` and put the result key in one Redis set per supplied filter with `SetAdd`. Here is a smaller version you can paste into `redis-cli` in a disposable database. I substituted readable descriptions for the payloads and short IDs for the composite keys.

```text
SET q:1 "PHP in Kyiv, full time" EX 300
SET q:2 "Java in Kyiv, any schedule" EX 300
SET q:3 "Java in Lviv, any schedule" EX 300
SADD keyword:PHP q:1
SADD keyword:Java q:2 q:3
SADD city:Kyiv q:1 q:2
SADD city:Lviv q:3
SADD schedule:FullTime q:1
SUNION keyword:Java city:Kyiv
SINTER keyword:Java city:Kyiv
```

| Cached query | Shares a filter | Can include this vacancy |
|---|---|---|
| q:1, PHP in Kyiv, full time | City and schedule | No |
| q:2, Java in Kyiv, any schedule | Keyword and city | Yes |
| q:3, Java in Lviv, any schedule | Keyword | No |

The original test looped over `keyword:Java` and then `city:Kyiv`, deleting each member's result. That is the union in the example. It returned all three IDs. The intersection returned just `q:2`.

There was also a typo in the cleanup. The city loop read `city:{city}` and removed members from `city:{keyword}`. The assertions checked that the result keys disappeared. They missed the stale references. Even with the typo fixed, deleting `q:1` via its city leaves references in the PHP and full-time sets. Test the index as well as the payload.

## An omitted filter means any value

Simply intersecting more sets breaks the example. If I intersect with `schedule:FullTime`, I lose `q:2` because it didn't specify a schedule. Give omitted filters an explicit bucket. Now add the fourth query, which has no keyword.

```text
SADD schedule:any q:2 q:3
SET q:4 "Any job in Kyiv, full time" EX 300
SADD keyword:any q:4
SADD city:Kyiv q:4
SADD schedule:FullTime q:4
SUNIONSTORE tmp:42:k keyword:Java keyword:any
EXPIRE tmp:42:k 30
SUNIONSTORE tmp:42:c city:Kyiv city:any
EXPIRE tmp:42:c 30
SUNIONSTORE tmp:42:s schedule:FullTime schedule:any
EXPIRE tmp:42:s 30
SINTER tmp:42:k tmp:42:c tmp:42:s
DEL tmp:42:k tmp:42:c tmp:42:s
```

For each dimension, take queries that accept this value **or** accept any value. Then intersect across dimensions. Redis returned `q:2` and `q:4`, in no guaranteed order. An empty `city:any` bucket doesn't need to exist.

These are diagnostic commands for a single Redis instance. The temporary keys materialize potentially huge sets. Use a unique suffix per invocation, and remember that a sequence of commands can interleave with other writers. The expiry limits leftovers after an interruption. In Redis Cluster the keys used together by a multi-key operation must share a hash slot.

The `any` bucket can become the largest set in the database. For a small fixed set of filters, another option is to enumerate the compatible query shapes. For three single-valued fields there are only eight combinations of exact and omitted. This is where my original notes started, with keys like `java:kyiv:backend,fullstack:2`. Once a filter can contain a list of categories, enumerating every compatible list becomes much less attractive.

## What I would need before trusting this cache

- **Match the search semantics.** Here Java is an exact tag. If Elasticsearch stems words, expands synonyms or ranks free text, the keyword set can miss a matching query. Cache only the shapes you can invalidate reliably, or invalidate a broader partition. For categories combined with OR, index a query under each accepted category. For AND, verify all required categories before relying on a match.
- **Keep the old values.** Moving a vacancy from Kyiv to Lviv affects both cities. Take the union of candidates computed from the before and after records. Deletion needs the before image. A notification containing just the deleted ID is too late unless those fields were saved elsewhere.
- **Invalidate the search, including empty pages.** A new top result can push the last item on page one onto page two. Indexing only the records currently returned misses inserts entirely. I would register a query family once and include a generation number in its page keys. Include sort order, tenant, visibility scope and all result-changing options in the cache identity. Sort and deduplicate unordered filter lists first.
- **Account for races.** A search can start before invalidation and finish afterwards. Read the generation before searching and write only under that generation. Register the family before its first fill. If the source index refreshes asynchronously, invalidate when the change is searchable or a refill may still see the old record.
- **Bound the lifetime.** A TTL on a result string doesn't expire its membership in other sets. Keep the membership list for each family so retirement can remove its pointers. Reconcile stale entries periodically. Keep a TTL on cached pages as a fallback for missed events.

The original idea of a nearly permanent cache depended on assumptions the demo didn't establish. I would first measure the number of families touched by a typical update and how often those families are read again.

## The other experiment used Redis as the search engine

The movie demo tried hashes, JSON and a search index. A hash worked well for scalar fields. JSON let the model keep an array of genres. The .NET controller built one filter for two operations. It fetched movies for a page and separately counted matches by year for the sidebar.

Here is a reconstruction with three invented records. It requires Redis with JSON and Search support. I ran both examples on Redis 8.12.2 with those modules loaded.

```text
FT.CREATE movies ON JSON PREFIX 1 movie: SCHEMA $.Title AS title TEXT $.Genres[*] AS genre TAG $.Year AS year NUMERIC SORTABLE $.Rating AS rating NUMERIC SORTABLE
JSON.SET movie:1 $ '{"Title":"Night Train","Genres":["Drama","Mystery"],"Year":2020,"Rating":8}'
JSON.SET movie:2 $ '{"Title":"Night Shift","Genres":["Drama"],"Year":2021,"Rating":7}'
JSON.SET movie:3 $ '{"Title":"Night Ferry","Genres":["Drama"],"Year":2020,"Rating":9}'
FT.SEARCH movies '@title:night @genre:{Drama} @year:[-inf 2020] @rating:[8 +inf]' NOCONTENT SORTBY rating DESC LIMIT 0 1 DIALECT 2
FT.AGGREGATE movies '@title:night @genre:{Drama} @year:[-inf 2020] @rating:[8 +inf]' GROUPBY 1 @year REDUCE COUNT 0 AS matches SORTBY 2 @matches DESC LIMIT 0 5 DIALECT 2
JSON.SET movie:3 $.Rating 6
FT.SEARCH movies '@title:night @genre:{Drama} @year:[-inf 2020] @rating:[8 +inf]' NOCONTENT SORTBY rating DESC LIMIT 0 1 DIALECT 2
```

The first search matched two movies and returned only `movie:3` because the page size was one. The aggregation still counted **two** matches for 2020. After lowering the rating of `movie:3`, the same search matched one movie and returned `movie:1`. The index tracked the JSON change. There was no cached answer to invalidate in this version.

A few details were easy to miss when translating the Redis commands into C#.

- `$.Genres[*]` indexes the individual strings. The `TAG` filter matches a genre, while `TEXT` tokenizes the title.
- The archived controller mixed nullable years with defaults of zero. A request supplying only an upper bound could take the lower-bound branch and silently ignore the upper bound. Use null for an omitted bound and test all four cases.
- The movie query and the aggregation should use the same predicate if the count describes the current result set. If the sidebar is meant to offer alternative years, omit just the year constraint from that aggregation. The two commands can observe different writes.

This is the year fragment I would use when rebuilding the controller. Only integers and fixed syntax enter the expression.

```csharp
static string? YearFilter(int? from = null, int? to = null)
{
    if (from is null && to is null) return null;
    if (from.HasValue && to.HasValue && from.Value > to.Value)
        throw new ArgumentException("Reversed year range");

    var lower = from?.ToString(System.Globalization.CultureInfo.InvariantCulture) ?? "-inf";
    var upper = to?.ToString(System.Globalization.CultureInfo.InvariantCulture) ?? "+inf";
    return $"@year:[{lower} {upper}]";
}
```

For `YearFilter(to: 2020)` expect `@year:[-inf 2020]`. Drop absent fragments and use `*` for an empty query. Handle user-supplied text and tags with a query builder or the appropriate escaping for their Redis query syntax.

I would use the first experiment when the existing search engine owns ranking and only a few popular queries need caching. I would consider the second when the data already lives in Redis and its search semantics fit. The experiments didn't compare throughput or show that replacing Elasticsearch would improve it.
