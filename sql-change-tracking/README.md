# Poll SQL Server Change Tracking without losing deletes

I wanted a small change feed for refreshing a search index or invalidating cache entries. SQL Server Change Tracking records which primary keys changed. Several updates can collapse into one entry, so it cannot reconstruct every intermediate value.

```sql
-- Inside a snapshot transaction, with @last supplied by the consumer
DECLARE @minimum bigint = CHANGE_TRACKING_MIN_VALID_VERSION(OBJECT_ID(N'dbo.Demo2'));
IF @minimum IS NULL OR @last IS NULL OR @last < @minimum
    THROW 50000, 'Reinitialize the consumer', 1;

DECLARE @next bigint = CHANGE_TRACKING_CURRENT_VERSION();
SELECT ct.SYS_CHANGE_VERSION, ct.SYS_CHANGE_OPERATION, ct.Id, d.*
FROM CHANGETABLE(CHANGES dbo.Demo2, @last) AS ct
LEFT JOIN dbo.Demo2 AS d ON d.Id = ct.Id
WHERE ct.SYS_CHANGE_VERSION <= @next
ORDER BY ct.SYS_CHANGE_VERSION, ct.Id;
SELECT @next AS NextCheckpoint;
```

Enable tracking on the database and then the primary-key table. The demo used two days of retention with automatic cleanup. Take the initial full copy and its baseline version from one consistent snapshot. Enable snapshot isolation before using the transaction pattern above.

Select `ct.Id` explicitly because a deleted row has no matching `d.Id`. Read the batch and upper watermark in the same snapshot, then commit. Persist `@next` only after downstream processing succeeds. Make retries idempotent. A consumer offline beyond retention may need a full reload.
