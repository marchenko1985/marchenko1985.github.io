# Return the ID of a keyword and domain pair in MySQL

A domain can have many keywords and a keyword can belong to several domains. I kept a separate ID for the relationship so other records could refer to that pair. The unique index on `(keyword_id, domain_id)` prevents duplicate relationships.

```text
+-------------+----------------+
| keyword     | domain         |
+-------------+----------------+
| foo         | example.com    |
| bar         | example.com    |
| hello world | helloworld.org |
+-------------+----------------+
```

## Schema for an empty database

```sql
CREATE TABLE IF NOT EXISTS keywords (
	id INT UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
	keyword  VARCHAR(255) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_general_ci;

CREATE TABLE IF NOT EXISTS domains (
	id INT UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
	domain  VARCHAR(255) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_general_ci;

CREATE TABLE IF NOT EXISTS keywords_domains (
	id INT UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
	keyword_id INT UNSIGNED NOT NULL,
	domain_id INT UNSIGNED NOT NULL,
	UNIQUE INDEX(keyword_id, domain_id),
	FOREIGN KEY(keyword_id) REFERENCES keywords(id) ON UPDATE CASCADE ON DELETE CASCADE,
	FOREIGN KEY(domain_id) REFERENCES domains(id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_general_ci;

CREATE VIEW keywords_domains_view AS
	SELECT keyword, domain FROM keywords_domains
	LEFT JOIN keywords ON keywords_domains.keyword_id = keywords.id
	LEFT JOIN domains ON keywords_domains.domain_id = domains.id;
```

## Look up or create each row

Read `LAST_INSERT_ID()` on the same connection immediately after each insert. If the pair already exists the procedure returns its existing ID.

```sql
DELIMITER $$
CREATE PROCEDURE AddKeywordDomain(keyword_in VARCHAR(255), domain_in VARCHAR(255))
BEGIN
	DECLARE keyword_in_id INT DEFAULT 0;
	DECLARE domain_in_id INT DEFAULT 0;
	DECLARE keyword_domain_id INT DEFAULT 0;

	SELECT id INTO domain_in_id FROM domains WHERE domain = domain_in LIMIT 1;
	IF domain_in_id = 0 THEN
		INSERT INTO domains VALUES(NULL, domain_in);
		SET domain_in_id = LAST_INSERT_ID();
	END IF;

	SELECT id INTO keyword_in_id FROM keywords WHERE keyword = keyword_in LIMIT 1;
	IF keyword_in_id = 0 THEN
		INSERT INTO keywords VALUES(NULL, keyword_in);
		SET keyword_in_id = LAST_INSERT_ID();
	END IF;

	SELECT id INTO keyword_domain_id FROM keywords_domains WHERE keyword_id = keyword_in_id AND domain_id = domain_in_id LIMIT 1;
	IF keyword_domain_id = 0 THEN
		INSERT INTO keywords_domains VALUES(NULL, keyword_in_id, domain_in_id);
		SET keyword_domain_id = LAST_INSERT_ID();
	END IF;

	SELECT keyword_domain_id;
END$$
DELIMITER ;
```

```sql
CALL AddKeywordDomain('foo', 'example.com');
CALL AddKeywordDomain('bar', 'example.com');
CALL AddKeywordDomain('hello world', 'helloworld.org');
```

Call the first example twice and compare the returned IDs. The check followed by an insert works for a single writer. Concurrent writers can both see a missing row. Keep the unique constraints and handle a duplicate by retrieving the winning row or use an atomic upsert.
