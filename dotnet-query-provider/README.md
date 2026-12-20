# Trace a LINQ Where expression through a custom query provider

In [Program.cs](Program.cs), the SQLite database lives only as long as the connection stays open. I opened it once, inserted Michael and Kira, then asked a small LINQ provider to find both rows.

```csharp
public class ApplicationContext: DbContext {
  // ...
  public DbSet<Customers> Customers { get; set; }
}
```

`Queryable.Where` builds an expression tree. `CreateQuery<TElement>` wraps that tree in another query. Enumerating the result calls `Execute<IEnumerable<T>>` via `GetEnumerator`. That is where Dapper finally sees SQL.

In `QueryTranslator.VisitMethodCall`, unwrap the quoted lambda and visit its body. Here the left side is the `City` column and the right side is the literal `"Kiev"`. A captured variable would instead be a member of a closure. Even `StartsWith` would require a method translator. The example handles simple comparisons with literals and writes values into SQL directly. Use bound parameters before accepting external values.

[Expression visitor tutorial](https://github.com/muhamad/iqueryable/blob/main/tut/02-Where_and_reusable_Expression_tree_visitor.md) · [Project settings](dependencies.txt)
