# Count views per session in BigQuery

Start a new session after at least 30 minutes of inactivity. Use `LAG` to find the previous event for each user, then take a running sum of session starts. The sequence number breaks ties when a view and an application share a timestamp.

```sql
WITH gaps AS (
  SELECT *, LAG(ts) OVER (PARTITION BY uid ORDER BY ts, seq) AS prev
  FROM events
), numbered AS (
  SELECT *, SUM(IF(prev IS NULL OR TIMESTAMP_DIFF(ts, prev, MINUTE) >= 30, 1, 0))
    OVER (PARTITION BY uid ORDER BY ts, seq ROWS UNBOUNDED PRECEDING) AS session_no
  FROM gaps
)
SELECT uid, session_no, COUNTIF(action = 'view') AS views
FROM numbered
GROUP BY uid, session_no
ORDER BY uid, session_no;
```

The [eleven sample events](sessions.sql) yield view counts of 3, 2 and 1 for the first user and 1 and 1 for the second. That gives 8 views in 5 sessions, or 1.6 views per session. Group by both user and session number because numbering restarts for each user. Filtering out applications before `LAG` could split an active session. `COUNTIF` also keeps sessions with zero views.
