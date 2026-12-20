# Converting between Unix seconds and UTC in SQL Server

Unix timestamps count seconds from midnight on January 1, 1970 UTC. The original example used `GETDATE()`, which introduces the server's local offset when its clock uses local time.

```sql
DECLARE @epoch datetime2 = '1970-01-01T00:00:00';
SELECT DATEADD(SECOND, 1282234070, @epoch) AS utc_time;
SELECT DATEDIFF_BIG(SECOND, @epoch, SYSUTCDATETIME()) AS unix_seconds;
```

The first result is `2010-08-19 16:07:50` UTC. The second uses `DATEDIFF_BIG`, available since SQL Server 2016, because ordinary `DATEDIFF` overflows a signed 32-bit count of seconds in January 2038. On versions where `DATEADD` takes an `int`, that limit still applies in the opposite direction.
