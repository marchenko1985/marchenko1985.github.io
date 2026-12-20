# Profiling a slow XAMPP page with Xdebug, Webgrind and MySQL

For a slow PHP request I wanted two views. The PHP profile showed which call paths took time. MySQL logs showed the statements that actually reached the database. Many fast queries can add up even when the slow query log is empty.

## PHP call graph

The 2010 setup used Webgrind in `C:\xampp\htdocs\webgrind` and Xdebug 2. A safer variation keeps profiles outside the document root. Create `C:\xampp\profiles`, give the Apache account write access and point Webgrind at the same directory.

```ini
xdebug.profiler_output_dir = "C:\xampp\profiles"
xdebug.profiler_output_name = "cachegrind.out.%t.%p"
xdebug.profiler_enable = 1
```

After editing Apache's `php.ini`, restart Apache, request the page once, then open `http://localhost/webgrind`. Compare the time spent in a function itself with the time including its callees. Keep the viewer local. Xdebug 3 replaced these settings with [profiling mode and output settings](https://xdebug.org/docs/profiler).

## SQL statements

In the local MySQL configuration at `C:\xampp\mysql\bin\my.ini`, the original switches were:

```ini
[mysqld]
general_log = 1
slow_query_log = 1
```

Restart MySQL after changing the file. My logs were under `C:\xampp\mysql\data`, but filenames depend on the server configuration. Check the actual destinations and slow-query threshold.

```sql
SHOW VARIABLES WHERE Variable_name IN
  ('log_output', 'general_log_file', 'slow_query_log_file', 'long_query_time');
```

Reproduce the request with test data and restore the previous logging and profiling settings. General logging can capture sensitive values and fill the disk quickly.
