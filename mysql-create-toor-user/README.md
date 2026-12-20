# Check which MySQL account a local connection uses

The old setup created several `toor` accounts with the same username and different host parts. MySQL treats each user and host pair as a distinct account. A local socket connection and a TCP connection can match different grants.

```sql
SELECT USER(), CURRENT_USER();
SHOW GRANTS FOR CURRENT_USER;
```

`USER()` describes the login and client host. `CURRENT_USER()` identifies the account MySQL selected for authorization in this session. I’ve left out the original server-wide grants. For an application database, see the [single-database account example](../../01/mysql-queries-2-create-user-and-db/README.md).
