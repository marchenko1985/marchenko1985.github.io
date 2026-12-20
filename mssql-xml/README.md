# Generate one XML fragment per SQL Server row with XQuery

`FOR XML PATH` wraps each row in an `Item` element. `nodes()` then provides a context for each call to `query()`. The original comments swapped the name and email. Here the address goes in the link and the name becomes its label.

```sql
DECLARE @items xml = (
    SELECT Email, Name
    FROM (VALUES ('alex@example.com', 'Alex'), ('oleg@example.com', 'Oleg')) AS people(Email, Name)
    FOR XML PATH('Item'), ELEMENTS, TYPE
);

SELECT x.y.query('<html><a href="mailto:{data(Email)}">{data(Name)}</a></html>') AS Html
FROM @items.nodes('/Item') AS x(y);
```

![Original SQL Server query results](sql_xml10.png)

I first tried to load the entire XQuery expression from a template table. SQL Server reported “The argument 1 of the XML data type method "query" must be a string literal.” My workaround constructed a batch with `sp_executesql`. That makes the template executable SQL. Keep the expression fixed when only the data changes. Use `sql:variable()` for additional scalar values.
