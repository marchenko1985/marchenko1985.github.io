# Preview MySQL DROP TABLE statements from a schema dump

I wanted to empty a disposable database while keeping the database itself. `mysqldump --no-data --add-drop-table` emits a drop statement before each table definition. The original one-liner piped every line starting with `DROP` straight into MySQL. That was broader than intended and left no chance to check the target.

Make a separate backup with data first. This preview writes only table drops to a file for review. A schema-only dump won’t recover any rows.

```bash
mysqldump -u dev -p --no-data --add-drop-table notes_dev > schema.sql &&
  grep '^DROP TABLE ' schema.sql > drop-tables.sql
cat drop-tables.sql
```

Check the server and database, table names, views and foreign-key dependencies before executing a reviewed file. The extracted lines lose the dump’s session settings, so dependency order can matter. MySQL DDL generally commits implicitly.

```bash
mysql -u dev -p notes_dev < drop-tables.sql
```
