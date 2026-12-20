# Create a MySQL database and a local development account

For a disposable project, give the account access to one database. This version uses MySQL 8 syntax and `utf8mb4`. The original used a wildcard host and the older `utf8` character set. Replace the password placeholder before running the example.

```sql
CREATE DATABASE notes_dev CHARACTER SET utf8mb4;
CREATE USER 'notes_dev'@'localhost' IDENTIFIED BY '<LOCAL_PASSWORD>';
GRANT ALL PRIVILEGES ON notes_dev.* TO 'notes_dev'@'localhost';
SHOW GRANTS FOR 'notes_dev'@'localhost';
```

The host is part of the account name. Dropping the user leaves the database intact. The last statement below permanently removes all project tables and data.

```sql
DROP USER 'notes_dev'@'localhost';
DROP DATABASE notes_dev;
```
