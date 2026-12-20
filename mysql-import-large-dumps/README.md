# Importing a large MySQL dump from the shell

When a web importer hits an upload or request timeout, stream the SQL file into the MySQL client. In Bash, point it at an existing empty database and enter the password at the prompt.

```bash
mysql -u username -p database_name < filename.sql
```

Check the dump for `USE` and `DROP` statements first. They can change the target or replace existing objects. A failed import can leave a partially populated database.

To produce a single-database dump from the source server:

```bash
mysqldump -u username -p database_name > filename.sql
```

The shell truncates an existing output file before starting the command. Use a new filename and check the exit status before relying on the backup.
