WITH events AS (
  SELECT 1 AS uid, TIMESTAMP('2001-01-01 07:01:00') AS ts, 0 AS seq, 'view' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 07:02:00') AS ts, 1 AS seq, 'view' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 07:03:00') AS ts, 2 AS seq, 'view' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 07:04:00') AS ts, 3 AS seq, 'apply' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 12:01:00') AS ts, 4 AS seq, 'view' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 12:02:00') AS ts, 5 AS seq, 'view' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 12:03:00') AS ts, 6 AS seq, 'apply' AS action
  UNION ALL SELECT 1 AS uid, TIMESTAMP('2001-01-01 19:01:00') AS ts, 7 AS seq, 'view' AS action
  UNION ALL SELECT 2 AS uid, TIMESTAMP('2001-01-01 07:01:00') AS ts, 8 AS seq, 'view' AS action
  UNION ALL SELECT 2 AS uid, TIMESTAMP('2001-01-01 18:01:00') AS ts, 9 AS seq, 'view' AS action
  UNION ALL SELECT 2 AS uid, TIMESTAMP('2001-01-01 18:01:00') AS ts, 10 AS seq, 'apply' AS action
), gaps AS (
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
