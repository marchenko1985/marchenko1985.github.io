# Querying DataTable column names with LINQ

`DataTable.Columns` exposes a non-generic collection. `Cast<DataColumn>()` gives LINQ a typed sequence, so the query can filter on `ColumnName`. This returns names in column order and skips only the exact name `Month`.

```csharp
var q = from x in dt.Columns.Cast<DataColumn>()
    where x.ColumnName != "Month"
    select x.ColumnName;
```
