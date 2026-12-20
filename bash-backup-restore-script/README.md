# Pair a website archive with a MySQL dump by backup date

My interactive restore listed `www-DATE.tar.gz` files with `whiptail`, then looked for a database dump with a different prefix from the backup job. Keep each pair together. A partial backup should never appear in the restore menu.

## Backup

The scheduled job needs a configured MySQL client login and a private backup directory outside the web root. This example refuses to overwrite a completed day. Use a maintenance window if database rows must correspond exactly to uploaded files.

```bash
#!/usr/bin/env bash
set -euo pipefail
umask 077
root="$HOME/backups"
day=$(date +%F)
mkdir -p "$root"
mkdir "$root/$day.partial"
tar -czf "$root/$day.partial/www.tar.gz" -C /home/example www
mysqldump --single-transaction example > "$root/$day.partial/db.sql"
test -s "$root/$day.partial/db.sql"
test ! -e "$root/$day"
mv -T "$root/$day.partial" "$root/$day"
```

`--single-transaction` gives a consistent snapshot for transactional tables such as InnoDB. Keep a separate off-machine copy. My original daily job deleted everything older than 30 days in one directory. Scope retention to completed backup sets and check the latest restore first.

## Rehearse the restore

Use a trusted archive, an empty staging directory and a freshly created test database. I dropped `--databases` from the dump command to avoid embedding a switch to the original database.

```bash
set -euo pipefail
backup="$HOME/backups/2012-04-25"
stage=$(mktemp -d)
tar -xzf "$backup/www.tar.gz" -C "$stage"
mysql example_restore < "$backup/db.sql"
printf 'Restored files under %s\n' "$stage"
```

![Date selector in the original restore script](132.png)

For the original Drupal site I cleared caches with `drush cc all` after restoring. Verify the test site uses the restored database before running Drupal commands.
