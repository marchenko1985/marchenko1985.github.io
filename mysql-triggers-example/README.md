# Keep previous MySQL row values with a BEFORE UPDATE trigger

My first test used one content row and one edit. Both the content ID and backup ID happened to be 1. The delete trigger compared those unrelated IDs. A second edit would leave stale data or delete another row’s history.

This version records `OLD.id` as `backup.content_id`. The before trigger saves the old value and the after triggers log successful operations. The delete trigger deliberately removes associated backups, so this is temporary history. Run only in a disposable schema because setup drops the example tables.

```sql
DROP TABLE IF EXISTS content;
CREATE TABLE IF NOT EXISTS content(
	id INT UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
	content TEXT NOT NULL
) ENGINE = INNODB DEFAULT CHARSET = utf8 COLLATE = utf8_general_ci;

DROP TABLE IF EXISTS backup;
-- Will store previous version of content
CREATE TABLE IF NOT EXISTS backup(
	content_id INT UNSIGNED NOT NULL,
	id INT UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
	content TEXT NOT NULL
) ENGINE = INNODB DEFAULT CHARSET = utf8 COLLATE = utf8_general_ci;

DROP TABLE IF EXISTS log;
CREATE TABLE IF NOT EXISTS log(
	id INT UNSIGNED NOT NULL PRIMARY KEY AUTO_INCREMENT,
	message TEXT NOT NULL,
	created TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE = INNODB DEFAULT CHARSET = utf8 COLLATE = utf8_general_ci;


DROP TRIGGER IF EXISTS log_content_added;
DELIMITER $$
CREATE TRIGGER log_content_added AFTER INSERT ON content
FOR EACH ROW
BEGIN
	INSERT INTO log SET message = concat(new.id, ' added');
END$$
DELIMITER ;

DROP TRIGGER IF EXISTS log_content_updated;
DELIMITER $$
CREATE TRIGGER log_content_updated AFTER UPDATE ON content
FOR EACH ROW
BEGIN
	INSERT INTO log SET message = concat(new.id, ' updated');
END$$
DELIMITER ;

DROP TRIGGER IF EXISTS log_content_deleted;
DELIMITER $$
CREATE TRIGGER log_content_deleted AFTER DELETE ON content
FOR EACH ROW
BEGIN
	INSERT INTO log SET message = concat(old.id, ' deleted');

	-- Cleanup backups
	DELETE FROM backup WHERE content_id = old.id;
END$$
DELIMITER ;

DROP TRIGGER IF EXISTS backup_content;
DELIMITER $$
CREATE TRIGGER backup_content BEFORE UPDATE ON content
FOR EACH ROW
BEGIN
	INSERT INTO backup SET content_id = old.id, content = old.content;
END$$
DELIMITER ;
```

## Test two edits on one row

```sql
INSERT INTO content SET content = 'Hello World!';
SET @id = LAST_INSERT_ID();
UPDATE content SET content = 'Lorem ipsum' WHERE id = @id;
UPDATE content SET content = 'Third value' WHERE id = @id;
SELECT content FROM backup WHERE content_id = @id ORDER BY id;
DELETE FROM content WHERE id = @id;
SELECT COUNT(*) FROM backup WHERE content_id = @id;
SELECT message FROM log ORDER BY id;
```

The first query should return `Hello World!` and `Lorem ipsum`. After deletion the backup count should be zero and the log should show add, update, update and delete.
