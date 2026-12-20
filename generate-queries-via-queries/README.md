# Generating SQL Server CRUD statements from column metadata

For `dbo.ChannelEvents` I needed three synchronized lists from the same columns. Given writable columns `Name` and `StartDate`, the lists should look like this:

```text
[Name], [StartDate]
@Name, @StartDate
[Name] = @Name, [StartDate] = @StartDate
```

The 2010 script used `FOR XML PATH` and trimmed a trailing comma. This SQL Server 2017+ version uses ordered `STRING_AGG` with database compatibility level 110 or later. It prints SQL for review. It assumes a single identity column that uniquely identifies each row and ordinary column names suitable for parameter names.

```sql
DECLARE @table nvarchar(517) = N'[dbo].[ChannelEvents]';
DECLARE @object int = OBJECT_ID(@table, 'U');
DECLARE @key sysname, @columns nvarchar(max), @params nvarchar(max),
        @assignments nvarchar(max);

SELECT @key = name FROM sys.identity_columns WHERE object_id = @object;
IF @key IS NULL THROW 50000, 'Expected a table with an identity column', 1;

SELECT
  @columns = STRING_AGG(CONVERT(nvarchar(max), QUOTENAME(name)), ', ')
             WITHIN GROUP (ORDER BY column_id),
  @params = STRING_AGG(CONVERT(nvarchar(max), '@' + name), ', ')
            WITHIN GROUP (ORDER BY column_id),
  @assignments = STRING_AGG(CONVERT(nvarchar(max), QUOTENAME(name) + ' = @' + name), ', ')
                 WITHIN GROUP (ORDER BY column_id)
FROM sys.columns
WHERE object_id = @object AND is_identity = 0 AND is_computed = 0
  AND generated_always_type = 0 AND system_type_id <> 189;

IF @columns IS NULL THROW 50001, 'No writable columns', 1;
DECLARE @filter nvarchar(300) = ' WHERE ' + QUOTENAME(@key) + ' = @' + @key;
SELECT
  'INSERT INTO ' + @table + ' (' + @columns + ') VALUES (' + @params
      + '); SELECT SCOPE_IDENTITY() AS LAST_ID;' AS CreateQuery,
  'SELECT * FROM ' + @table AS ReadAllQuery,
  'SELECT * FROM ' + @table + @filter AS ReadOneQuery,
  'UPDATE ' + @table + ' SET ' + @assignments + @filter AS UpdateQuery,
  'DELETE FROM ' + @table + @filter AS DeleteQuery;
```

`ROWGUIDCOL` and `IDENTITY` are different properties. An identity column alone does not enforce uniqueness, so check the actual key before using the update or delete. Type 189 excludes `rowversion`. Bind values separately when executing the generated commands. Using `SCOPE_IDENTITY()` in the insert batch avoids returning an identity generated inside a trigger.
