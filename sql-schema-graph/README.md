# Drawing a SQL Server schema when the foreign keys are missing

I wanted to follow relationships through a SQL Server 2005 database. Drawing only declared foreign keys left gaps. Drawing every column that looked like an ID made guesses look just as convincing as constraints.

The useful part of the experiment was keeping the evidence for each arrow. The graph used Cytoscape.js, but the same export would work in another viewer. These examples use invented table names.

| Edge | Evidence | Example |
| --- | --- | --- |
| Physical | SQL Server has a foreign key | OrderLine.OrderID references Orders.ID |
| Virtual | Someone documented a target on the source column | Orders.OwnerID has an extended property pointing to dbo.Person.ID |
| Maybe | The names fit a convention | Orders.PersonID resembles Person plus ID |

All arrows go from the table carrying the reference to the table it points to. A virtual relationship documents intent. SQL Server won't enforce it.

## Start with the catalog

Keep schema names, column names and the position within a composite key in the export. Only collapse those details when drawing a table-level view.

```sql
SELECT s.object_id AS src_id, t.object_id AS dst_id,
       QUOTENAME(SCHEMA_NAME(s.schema_id)) + '.' + QUOTENAME(s.name) AS src,
       sc.name AS src_column,
       QUOTENAME(SCHEMA_NAME(t.schema_id)) + '.' + QUOTENAME(t.name) AS dst,
       tc.name AS dst_column,
       fk.name AS constraint_name, fkc.constraint_column_id AS position,
       fk.is_disabled, fk.is_not_trusted
FROM sys.foreign_key_columns AS fkc
JOIN sys.foreign_keys AS fk ON fk.object_id = fkc.constraint_object_id
JOIN sys.tables AS s ON s.object_id = fkc.parent_object_id
JOIN sys.tables AS t ON t.object_id = fkc.referenced_object_id
JOIN sys.columns AS sc ON sc.object_id = s.object_id
  AND sc.column_id = fkc.parent_column_id
JOIN sys.columns AS tc ON tc.object_id = t.object_id
  AND tc.column_id = fkc.referenced_column_id;
```

A constraint can be disabled or untrusted. Those flags matter when deciding whether existing rows are safe to join.

## Recover relationships recorded outside the constraints

The database used a custom column-level extended property. The property contained a fully qualified target such as `dbo.Person.ID`. Here's a generic version using an example property name. Substitute the convention used by the database.

```sql
SELECT SCHEMA_NAME(t.schema_id) AS src_schema, t.name AS src_table,
       c.name AS src_column, CAST(p.value AS nvarchar(4000)) AS target_path
FROM sys.extended_properties AS p
JOIN sys.tables AS t ON t.object_id = p.major_id
JOIN sys.columns AS c ON c.object_id = t.object_id AND c.column_id = p.minor_id
WHERE p.class = 1 AND p.name = N'VirtualReference';
```

The original query stripped everything after the last dot to get the target table. I'd keep the full path and resolve it against the catalog before drawing the edge. Report missing targets separately. A rename can leave the annotation behind.

## Generate a review list

The last pass joined source column names against the concatenation of a candidate table and column name. The original also normalized a trailing `IDs` to `ID`. That can reveal a list of IDs stored in one field, which is particularly risky to interpret as an ordinary join.

```sql
WITH targets AS (
  SELECT t.object_id, t.name + c.name AS candidate
  FROM sys.tables AS t
  JOIN sys.columns AS c ON c.object_id = t.object_id
  WHERE c.name = N'ID'
)
SELECT s.object_id AS src_id, c.name AS src_column, t.object_id AS dst_id
FROM sys.tables AS s
JOIN sys.columns AS c ON c.object_id = s.object_id
JOIN targets AS t ON LOWER(c.name) = LOWER(t.candidate);
```

This narrower version only considers target columns named ID. A column called PersonID could still match both sales.Person and archive.Person. Check uniqueness, compatible types and actual application queries. A quick orphan check helps eliminate bad candidates.

```sql
SELECT TOP (20) o.PersonID
FROM dbo.Orders AS o
LEFT JOIN dbo.Person AS p ON p.ID = o.PersonID
WHERE o.PersonID IS NOT NULL AND p.ID IS NULL;
```

Finding no orphans is weak evidence. Two unrelated identity columns can cover the same range.

## Draw one arrow per table pair

The prototype added physical edges first, then virtual edges, then guesses. It skipped a pair already drawn. This rewrite keeps the strongest visible edge and retains all the evidence for inspection. Normalize the rows to the same source and target table IDs first.

```js
function tableEdges(physical, virtual, maybe) {
  const pairs = new Map()
  for (const [kind, rows] of Object.entries({ physical, virtual, maybe })) {
    for (const row of rows) {
      const source = String(row.src_id)
      const target = String(row.dst_id)
      const key = JSON.stringify([source, target])
      if (!pairs.has(key)) {
        pairs.set(key, { data: { source, target, kind, evidence: [] } })
      }
      pairs.get(key).data.evidence.push({ ...row, kind })
    }
  }
  return [...pairs.values()]
}
```

Use the same string IDs for the nodes. IDs are local to a database snapshot. Keep schema-qualified names for labels.

I used the `cose` layout and styled edges by kind. I'd start with guessed edges hidden, then reveal them only around the table under investigation. For a table with both BillingAddressID and ShippingAddressID, clicking the single arrow should still show both column mappings.

The [earlier Cytoscape.js examples](../../../2022/10/cytoscape-js-graph/README.md) cover rendering and highlighting.
