# Fill missing dates in MySQL reports with a calendar table

Start the report from a complete set of dates and left join the facts. This procedure fills an inclusive date range. The primary key and `INSERT IGNORE` let two calls overlap. The example produces seven rows in a fresh calendar.

```sql
CREATE TABLE IF NOT EXISTS calendar(
	calendar_date DATE NOT NULL PRIMARY KEY
);

DELIMITER $$
CREATE PROCEDURE FillCalendar(start_date DATE, end_date DATE)
BEGIN
	DECLARE crt_date DATE;
	SET crt_date = start_date;
	WHILE crt_date <= end_date DO
		INSERT IGNORE INTO calendar VALUES(crt_date);
		SET crt_date = ADDDATE(crt_date, INTERVAL 1 DAY);
	END WHILE;
END$$
DELIMITER ;

CALL FillCalendar('2013-01-01', '2013-01-03');
CALL FillCalendar('2013-01-01', '2013-01-07');
```

See [daily payments in Sakila](../mysql-payment-table-analysis/README.md) for the join. MySQL 8 can also generate a short range in a recursive CTE.
