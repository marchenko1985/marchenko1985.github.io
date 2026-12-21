# Implementing a LINQ provider and finding where Take disappears

I wanted to understand how a call to `Where` on a C# object can turn into a query that runs in SQLite. The part that finally made it click was watching two calls on exactly the same query produce different SQL.

```csharp
var tracks = SqliteQueryable.From<Track>(path);
int min = 200_000;
var q = tracks.Where(t => t.GenreId == 1 && t.Milliseconds > min)
              .OrderByDescending(t => t.Milliseconds).Take(5);

var rows = q.ToList();
Console.WriteLine(rows.Count); // 5
Console.WriteLine(q.Count());  // 6 in our provider
```

Six tracks matched. The first call returned IDs 7, 6, 5, 4 and 3 in that order. The second answer is a bug. Both counts should be five.

[Demo.cs](Demo.cs) combines the SQLite provider from the experiment into one file with a new eight-row fixture. I kept the bug so it's easy to reproduce. The [earlier Dapper experiment](../../../2022/08/dotnet-query-provider/README.md) is a smaller introduction to translating a predicate.

## Run it

I used the .NET 10 SDK on Linux with the system SQLite library. The original project pulled in a bundled native SQLite with a security advisory. This version uses Microsoft.Data.Sqlite.Core and the system provider instead. On Debian the development package supplies the unversioned library name.

```sh
sudo apt install libsqlite3-dev
dotnet run --file Demo.cs
```

The program creates a temporary database and removes it on exit. These are the two statements it logged, wrapped for readability.

```sql
SELECT * FROM [Track]
WHERE (([GenreId] = @p0) AND ([Milliseconds] > @p1))
ORDER BY [Milliseconds] DESC LIMIT 5;

SELECT COUNT(*) FROM [Track]
WHERE (([GenreId] = @p0) AND ([Milliseconds] > @p1));
```

## Who owns the expression?

The two interfaces I needed were `IQueryable<T>` and `IQueryProvider`. The query holds an expression and a reference to the provider. The provider builds more queries and eventually executes one.

The root query starts with `Expression.Constant(this)`. Because the source is an `IQueryable<Track>`, the compiler can supply the predicate to `Queryable.Where` as an expression tree. Each operator wraps the previous expression in another method call. The provider's generic factory is tiny.

```csharp
public IQueryable<TElement> CreateQuery<TElement>(Expression expression)
    => new Query<TElement>(this, expression);
```

The wrapper implements `IOrderedQueryable<T>` so that `OrderByDescending` can return an ordered query and `ThenBy` can accept it. The tree carries the actual sort instructions. No database connection is needed to build it.

```text
Take
  OrderByDescending
    Where
      Constant(root)
      Quote(t => t.GenreId == 1 && t.Milliseconds > closure.min)
    Quote(t => t.Milliseconds)
  5
```

Now the paths split. `ToList()` enumerates the wrapper. Its `GetEnumerator()` calls `Provider.Execute<IEnumerable<T>>(Expression)`. Calling `q.Count()` builds another method call around the whole tree and invokes `Execute<int>` directly. It never sees the list we just materialized.

## Turning the tree into rows

Follow these four pieces in the sample if you want to implement another backend.

1. **PartialEvaluator** evaluates subtrees independent of the row. The captured variable appears as a field on a compiler-generated closure. Reading it produces 200000. The expression involving `t.Milliseconds` has to survive for translation. This step can execute application code, so I would only use it with trusted expressions.
2. **QueryPlan** walks the source argument first, unquotes the lambdas and collects predicates, ordering, offset, limit and terminal operation. A fresh `OrderBy` starts a new ordering. `ThenBy` appends to it.
3. **SqlEmitter** translates member access to columns and binds values separately. Here `@p0` is 1 and `@p1` is 200000. Equality against null needs `IS NULL`. String patterns need escaping so a literal percent sign doesn't turn into a wildcard.
4. **RecordMaterializer** looks up the single public constructor and matches its parameter names to reader ordinals. For `record Track(int TrackId, int GenreId, int Milliseconds)` it builds a constructor call with typed reader calls for those three columns. It compiles that function once per execution and reuses it for each row.

Moving the predicate into a `Func<Track, bool>` changes the experiment. The compiler can then pick `Enumerable.Where`, which reads the source and filters in memory. I check the emitted SQL whenever I'm unsure where the work happened.

## Why the flat plan fails

The emitter recognized a count and discarded the ordering and pagination together. Removing ordering alone would be harmless here. Removing the limit changes the input to the aggregate. A correct translation can preserve the inner query.

```sql
SELECT COUNT(*) FROM (
    SELECT 1 FROM [Track]
    WHERE [GenreId] = @p0 AND [Milliseconds] > @p1
    ORDER BY [Milliseconds] DESC LIMIT 5
) AS page;
```

A second test I'd add is `tracks.OrderBy(t => t.TrackId).Take(2).Where(t => t.GenreId == 2)`. The first two tracks belong to genre 1, so the answer is empty. Moving the filter before the limit incorrectly returns track 8.

For a small provider I'd reject compositions that need a second query level until I could represent that boundary explicitly. A list of supported method names is insufficient. Their order matters too.

## How much can be shared?

The archived CSV version rewrote query operators to their Enumerable equivalents and compiled lambdas over local rows. That made projections straightforward. The Elasticsearch version translated predicates into term and range queries and used `from` and `size` for paging. The SQLite and search experiments covered a small single-table subset without arbitrary projections.

If the problem is simply giving people SQL access to a new source, I'd start with [the Calcite experiment](../calcite-sql/README.md). Here the interesting part was learning what we take responsibility for when the public API accepts ordinary LINQ.
