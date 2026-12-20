# Diagnose a MySQL cp1251 and UTF-8 mismatch before converting a dump

My original recovery note said to convert the dump to “ANSI” in Notepad++, replace `cp1251` with `utf8` and import it. That depended on the Windows code page and the bytes in one particular file. I didn’t record either, so those steps can’t be applied reliably to another dump.

[Watch the original encoding repair](https://www.youtube.com/watch?v=hCciKNiE2TQ)

Keep an untouched backup. On a copy, compare a known word with the stored bytes and check the connection settings.

```sql
SHOW CREATE TABLE articles;
SELECT id, title, HEX(title) FROM articles WHERE id = 1;
SELECT @@character_set_client, @@character_set_connection, @@character_set_results;
```

For example, the Cyrillic letter `Я` is `DF` in Windows-1251 and `D0AF` in UTF-8. If the bytes are cp1251, decode them as cp1251 before converting. If the bytes already represent UTF-8 but the column declares cp1251, another conversion can corrupt them.

Check the dump’s `SET NAMES` separately from its table definitions. Changing a declaration doesn’t transcode the data. Restore into a scratch database and compare known text and hex values before replacing anything.
