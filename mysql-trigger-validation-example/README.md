# Share validation between MySQL insert and update triggers

My 2013 MySQL installation parsed `CHECK` constraints without enforcing them. MySQL 8.0.16 introduced enforcement. On older servers the two triggers below call the same procedure and use `SIGNAL` to reject the row.

I corrected the email pattern’s first anchor from `$` to `^`. The original rejected ordinary addresses before it could test the domain. This is a shape check only. Run each failing statement separately in a fresh schema.

```sql
-- SCHEMA
-- ***********************************************************************


CREATE TABLE IF NOT EXISTS customer (
	id INT NOT NULL auto_increment,
	age INT NOT NULL,
	name varchar(128) not null,
	email varchar(128) not null,
	PRIMARY KEY (id),
	UNIQUE KEY email (email)
	-- On MySQL 8.0.16+ use CHECK (age >= 18) on the age column.
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;



-- STORED PROCEDURES
-- ***********************************************************************


DELIMITER $$
CREATE PROCEDURE validate_customer(
	IN age INT,
	IN email VARCHAR(128)
)
DETERMINISTIC
NO SQL
BEGIN
	IF age < 18 THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Age must be at least 18';
	END IF;
	IF NOT (email REGEXP '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$') THEN
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Wrong email';
	END IF;
END$$
DELIMITER ;



-- TRIGGERS
-- ***********************************************************************

DELIMITER $$
CREATE TRIGGER validate_customer_insert
BEFORE INSERT ON customer FOR EACH ROW
BEGIN
	CALL validate_customer(NEW.age, NEW.email);
END$$
DELIMITER ;

DELIMITER $$
CREATE TRIGGER validate_customer_update
BEFORE UPDATE ON customer FOR EACH ROW
BEGIN
	CALL validate_customer(NEW.age, NEW.email);
END$$
DELIMITER ;



-- RUN THEM ALL :)
-- ***********************************************************************

INSERT INTO customer VALUES (NULL, 10, 'Alex', 'alex@example.com'); -- Error Code: 1644: Age must be at least 18
INSERT INTO customer VALUES (NULL, 20, 'Alex', 'alex'); -- Error Code: 1644: Wrong email
SELECT * FROM customer; -- Will be empty
```

As a positive control, repeat the first insert with age 18. It should succeed. Reducing that row’s age to 17 should fail through the update trigger.
