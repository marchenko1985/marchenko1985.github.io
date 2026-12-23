# Copying SQL Server tables with bcp without changing their IDs

I found two PowerShell scripts from 2015 that copied a database one table at a time. The export enumerated tables in the SQL Server catalog and wrote files such as `dbo.Orders.bcp`. The import tried both a sequential loop and four parallel workers. A comment asked whether parallel reads would help on a single hard disk. I found no timings.

The first thing I'd test on a replay is whether customer 42 is still customer 42.

## Put the identity flag on the import

The export had `-E`. That flag tells bcp to keep identity values **when loading rows**. The import omitted it. If customer IDs have gaps, assigning fresh identities can break references even when every row arrived.

For a disposable test, create two databases named SourceDemo and TargetDemo. In each, create the same table.

```sql
CREATE TABLE dbo.Customers (
    CustomerId int IDENTITY(1,1) PRIMARY KEY,
    Name nvarchar(80) NOT NULL
);
```

Run this only in SourceDemo.

```sql
SET IDENTITY_INSERT dbo.Customers ON;
INSERT dbo.Customers (CustomerId, Name)
VALUES (1, N'Ada'), (42, N'Grace');
SET IDENTITY_INSERT dbo.Customers OFF;
```

Here is the reduced copy for a local SQL Server with integrated authentication and an empty destination.

```powershell
$file = Join-Path $PWD 'dbo.Customers.bcp'
bcp SourceDemo.dbo.Customers out $file -S localhost -T -n
if ($LASTEXITCODE -ne 0) { throw 'Customer export failed' }

bcp TargetDemo.dbo.Customers in $file -S localhost -T -n -E -b 10000 -h "TABLOCK,CHECK_CONSTRAINTS"
if ($LASTEXITCODE -ne 0) { throw 'Customer import failed' }
```

Native format (`-n`) assumes compatible columns in the same order. The file contains rows. Create the schema separately. Verify the IDs in TargetDemo before loading any dependent tables.

```sql
SELECT CustomerId, Name FROM dbo.Customers ORDER BY CustomerId;
```

Expect `1, Ada` and `42, Grace`. To expose the mistake, repeat in another freshly created target without `-E`. Both loads can report two rows even if the second target assigns IDs 1 and 2.

## Where parallelism fits

My old import disabled constraints, triggers and indexes before loading. I wouldn't copy those steps wholesale. Disabling a clustered index can make the table inaccessible. Re-enabling a foreign key without validating existing rows can leave it untrusted.

For a new copy I'd keep a manifest of source table, destination table, file and expected row count. Splitting filenames on dots only works until a schema or table name contains a dot.

- Export from a consistent source. Separate bcp processes on a changing database can capture orders and customers at different times.
- Load parent tables first. Run independent tables in parallel within a dependency level. Compare one worker with four on the same snapshot and check elapsed time and disk throughput.
- Treat `-b 10000` as a transaction boundary. Earlier batches can remain committed after a failure. Check the target before retrying, and reconcile missing IDs as well as row counts.
- If a load depends on trigger side effects, decide explicitly whether to use `FIRE_TRIGGERS`. If constraints were disabled, validate them with `WITH CHECK CHECK CONSTRAINT` before handing the database back.

The commands are a reconstruction for a local instance. I haven't rerun the database transfer. The [bcp option reference](https://learn.microsoft.com/en-us/sql/tools/bcp-utility) covers identity values, batches and table hints.
