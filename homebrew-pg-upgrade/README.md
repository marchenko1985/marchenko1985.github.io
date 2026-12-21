# PostgreSQL 14 to 18 on Homebrew when data checksums don't match

My first PostgreSQL 18 upgrade check stopped here.

```text
old cluster does not use data checksums but the new one does
```

PostgreSQL 18 enables checksums by default for new clusters. My Homebrew installation had already initialized a new data directory. The existing PostgreSQL 14 cluster had checksums disabled. Installing both versions side by side was fine. The two data directories needed matching settings for `pg_upgrade`.

## Check the directories before changing either one

These are the commands I'd keep from the Mac upgrade. Run the blocks separately in Bash as the cluster owner. Before stopping the old server, verify the backup can be restored, stop application writes and record the actual paths and extensions.

```sh
psql -d postgres -c 'SHOW data_directory' -c 'SHOW config_file' -c 'SHOW hba_file'
psql -d postgres -c 'SELECT extname, extversion FROM pg_extension'
```

Check extensions in each application database too. Install any required PostgreSQL 18 builds of shared libraries before upgrading. An extension's catalog entries can migrate while its compiled library still belongs to the old server.

```bash
brew install postgresql@18
brew services stop postgresql@14
brew services stop postgresql@18

oldbin="$(brew --prefix postgresql@14)/bin"
newbin="$(brew --prefix postgresql@18)/bin"
olddata="$(brew --prefix)/var/postgresql@14"
newdata="$(brew --prefix)/var/postgresql@18"

"$oldbin/pg_controldata" "$olddata" | grep -Ei 'cluster state|checksum'
"$newbin/pg_controldata" "$newdata" | grep -Ei 'cluster state|checksum'
```

The paths assume Homebrew defaults. Check that both clusters shut down cleanly and that the target is a fresh cluster with no application data. I ran the **new** upgrade binary from a writable working directory.

```bash
upgrade() {
  "$newbin/pg_upgrade" -b "$oldbin" -B "$newbin" \
    -d "$olddata" -D "$newdata" "$@"
}
upgrade --check
```

Lowercase flags refer to the old installation and uppercase flags to the new one. Using a function kept the check and the actual invocation identical.

## Resolve the mismatch

I chose to enable checksums on the old cluster. This modifies the source files and takes time proportional to the data that has to be processed. Allow for that downtime and use the old installation's utility while the server is stopped.

```bash
"$oldbin/pg_checksums" --enable -D "$olddata"
upgrade --check
```

The alternative I considered was initializing a fresh target with PostgreSQL 18's `initdb --no-data-checksums`. That keeps checksums disabled. Use a new empty directory and match the source locale and encoding. If using a custom target, make sure the service will actually start that directory.

Only after the check reports compatible clusters, run the upgrade. I used the default copy mode, which needs space for another copy of the data.

```bash
upgrade
```

## The server started, but could the other Mac connect?

My other surprise was configuration. The new cluster still had its own `postgresql.conf` and `pg_hba.conf`. The settings worth recovering in my case were the listening address and access from another Mac.

```bash
active_settings() {
  grep -Ev '^[[:space:]]*(#|$)' "$1"
}
diff -u <(active_settings "$olddata/postgresql.conf") \
        <(active_settings "$newdata/postgresql.conf")
diff -u <(active_settings "$olddata/pg_hba.conf") \
        <(active_settings "$newdata/pg_hba.conf")
```

Keep the order. PostgreSQL uses the first matching HBA rule. Review includes and `postgresql.auto.conf` separately. I'd restrict listening to the required interfaces and use a database-specific, role-specific rule with password authentication for the client. The original lab used trust authentication, which I wouldn't carry forward.

After reviewing the upgrade output and configuration, start the new service and follow the generated maintenance instructions. My run included these two passes.

```bash
brew services start postgresql@18
"$newbin/vacuumdb" --all --analyze-in-stages --missing-stats-only
"$newbin/vacuumdb" --all --analyze-only
"$newbin/psql" -d postgres -c 'SELECT version()' -c 'SHOW data_directory'
```

Repeat the connection test from the other machine with the application role, then exercise a query that uses each required extension. A local socket connection won't test the network rules. Keep the old installation and backup until those checks pass. Once applications write to the new cluster, the old copy no longer contains all the data.

References for the version-specific details are [pg_upgrade](https://www.postgresql.org/docs/18/pgupgrade.html) and [PostgreSQL 14 pg_checksums](https://www.postgresql.org/docs/14/app-pgchecksums.html).
