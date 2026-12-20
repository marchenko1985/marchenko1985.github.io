# Fetching rows 6 through 10 in SQL Server

For a page size of five, the second page starts at row 6. `ROW_NUMBER()` starts at 1 and `BETWEEN` includes both endpoints. The inner ordering assigns row numbers. The outer ordering makes SQL Server return those rows in sequence. This assumes `Branch.Id` is unique.

```sql
SELECT Paginated.Id, Paginated.Name, Paginated.RowNum
FROM (
    SELECT Branch.Id, Branch.Name, ROW_NUMBER() OVER (ORDER BY Branch.Id) AS RowNum
    FROM Branch
) AS Paginated
WHERE Paginated.RowNum BETWEEN 6 AND 10
ORDER BY Paginated.RowNum;
```
