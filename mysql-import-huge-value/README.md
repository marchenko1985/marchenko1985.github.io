# Check max_allowed_packet when a MySQL import disconnects

While restoring a dump on MySQL 5.5.8, I suspected a large INSERT after seeing `MySQL server has gone away`. Check the largest statement, which may contain many rows, against both the client and server packet limits. The error alone can also indicate a timeout or server restart.

```sql
SELECT @@GLOBAL.max_allowed_packet, @@SESSION.max_allowed_packet;
```

My test raised the server’s global limit to 128 MiB. This affects new connections and requires administrative privileges. Record the old value first and reconnect before retrying.

```sql
SET GLOBAL max_allowed_packet = 128 * 1024 * 1024;
```

```text
Query OK, 0 rows affected (0.03 sec)
```

That response confirms the setting changed. I didn’t save the result of the subsequent import. Check for partially imported rows before repeating a restore.
