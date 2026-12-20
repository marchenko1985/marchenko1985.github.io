# MySQL self-join for parent and child titles

For a two-level tree, join the table to itself once. The child row supplies `parent_id`, and the parent row supplies the title to prepend. The result should contain one row per child, even when two children share a parent.

```sql
CREATE TABLE IF NOT EXISTS `tree` (
    `id` int(11) NOT NULL AUTO_INCREMENT,
    `title` varchar(200) NOT NULL,
    `parent_id` int(11) DEFAULT NULL,
    PRIMARY KEY (`id`)
);

INSERT INTO `tree` (`id`, `title`, `parent_id`) VALUES
(1, 'parent1', NULL),
(2, 'parent2', NULL),
(3, 'parent3', NULL),
(4, 'child1', 1),
(5, 'child2', 1),
(6, 'child3', 3);
```

The filter excludes roots, whose `parent_id` is `NULL`.

```sql
SELECT child.id, CONCAT(parent.title, ' - ', child.title) AS title
FROM tree AS child
LEFT JOIN tree AS parent
ON child.parent_id = parent.id
WHERE child.parent_id IS NOT NULL
ORDER BY title;
```

Both children of `parent1` appear. The childless root `parent2` contributes no rows.

```
+----+------------------+
| id | title            |
+----+------------------+
|  4 | parent1 - child1 |
|  5 | parent1 - child2 |
|  6 | parent3 - child3 |
+----+------------------+
```

The sample has no foreign key. If a child refers to a missing parent, the `LEFT JOIN` keeps the child but MySQL returns `NULL` for the concatenated title. Use an `INNER JOIN` to omit orphans, or `CONCAT_WS(' - ', parent.title, child.title)` to show just the child's title in that case.
