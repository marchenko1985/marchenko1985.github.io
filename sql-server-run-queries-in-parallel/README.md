# Read four SQL Server result pages concurrently in C#

I tried reading four pages of 20,000 rows on one connection with Multiple Active Result Sets. MARS permits overlapping readers but its operations are not thread-safe. Use a separate pooled connection per worker for concurrent commands.

```csharp
const int pageSize = 20000;
var counts = new int[4];
Parallel.For(0, counts.Length, i =>
{
    using (var connection = new SqlConnection(connectionString))
    using (var command = connection.CreateCommand())
    {
        command.CommandText = @"SELECT Id FROM dbo.Items
            ORDER BY Id OFFSET @offset ROWS FETCH NEXT @size ROWS ONLY";
        command.Parameters.Add("@offset", SqlDbType.Int).Value = i * pageSize;
        command.Parameters.Add("@size", SqlDbType.Int).Value = pageSize;
        connection.Open();
        using (var reader = command.ExecuteReader())
            while (reader.Read()) counts[i]++;
    }
});
Console.WriteLine(string.Join(", ", counts));
```

This assumes a unique ordering key and a stable result set. Concurrent changes can shift page boundaries. The original query also joined a second table, so check uniqueness after the join. Compare elapsed time with a single streaming reader before assuming a speedup. [MARS considerations](https://learn.microsoft.com/dotnet/framework/data/adonet/sql/enabling-multiple-active-result-sets)
