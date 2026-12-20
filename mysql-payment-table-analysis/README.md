# Include missing payment dates and subtotals in a MySQL Sakila report

Grouping payments cannot produce a row for a day with no payments. In my [Sakila sample](https://dev.mysql.com/doc/sakila/en/) August 1 and 2 had payments, then the next date was August 16. A chart needed explicit zeros for August 3–15.

## Subtotals

```sql
SELECT staff_id, SUM(amount) AS total FROM sakila.payment GROUP BY staff_id WITH ROLLUP;
```

```text
+----------+----------+
| staff_id | total    |
+----------+----------+
|        1 | 33489.47 |
|        2 | 33927.04 |
|     NULL | 67416.51 |
+----------+----------+
```

With `WITH ROLLUP` the final row contains the grand total. The order of grouping expressions determines the subtotals. Grouping by year then month also gives a subtotal for each year.

```sql
SELECT
	YEAR(payment_date) AS payment_year,
	MONTH(payment_date) AS payment_month,
	SUM(amount) AS total
FROM sakila.payment
GROUP BY
	YEAR(payment_date),
	MONTH(payment_date)
	WITH ROLLUP;
```

```text
+--------------+---------------+----------+
| payment_year | payment_month | total    |
+--------------+---------------+----------+
|         2005 |             5 |  4824.43 |
|         2005 |             6 |  9631.88 |
|         2005 |             7 | 28373.89 |
|         2005 |             8 | 24072.13 |
|         2005 |          NULL | 66902.33 |
|         2006 |             2 |   514.18 |
|         2006 |          NULL |   514.18 |
|         NULL |          NULL | 67416.51 |
+--------------+---------------+----------+
```

## Include every day

Create the [calendar table and FillCalendar procedure](../fill-mysql-calendar-table/README.md) in the reporting database. Fill the entire period before aggregating. My first example populated only August and later asked for multiple months.

```sql
CALL FillCalendar('2005-07-01', '2006-03-01');

SELECT c.calendar_date, COALESCE(SUM(p.amount), 0) AS total
FROM calendar AS c
LEFT JOIN sakila.payment AS p
  ON p.payment_date >= c.calendar_date
 AND p.payment_date < c.calendar_date + INTERVAL 1 DAY
WHERE c.calendar_date BETWEEN '2005-08-01' AND '2005-08-31'
GROUP BY c.calendar_date
ORDER BY c.calendar_date;
```

Expect 31 rows. Put any staff filter in the join condition so it preserves dates with no matching payments. For the longer monthly report, group by the calendar columns.

```sql
SELECT
	YEAR(calendar.calendar_date) AS payment_year,
	MONTH(calendar.calendar_date) AS payment_month,
	IFNULL(SUM(payment.amount), 0) AS total
FROM calendar
LEFT JOIN sakila.payment AS payment ON calendar.calendar_date = DATE(payment.payment_date)
WHERE calendar.calendar_date BETWEEN '2005-07-01' AND '2006-03-01'
GROUP BY YEAR(calendar.calendar_date), MONTH(calendar.calendar_date) WITH ROLLUP;
```

The last month includes March 1 only. Extend the calendar and filter together to cover all of March.
