# Prefix WordPress post titles while excluding entire categories

The first query filtered individual joined rows. A post in both an allowed and an excluded category still matched through its allowed row. To exclude the whole post, group by post ID and reject any group with a forbidden category.

Run this in one MySQL session with the correct WordPress table prefix. The temporary table captures the IDs and original titles for review. Posts without a category stay out of the selection.

```sql
CREATE TEMPORARY TABLE rename_candidates AS
SELECT p.ID, p.post_title
FROM wp_posts AS p
JOIN wp_term_relationships AS r ON r.object_id = p.ID
JOIN wp_term_taxonomy AS t ON t.term_taxonomy_id = r.term_taxonomy_id
JOIN wp_terms AS term ON term.term_id = t.term_id
WHERE p.post_type = 'post' AND t.taxonomy = 'category'
  AND p.post_title NOT LIKE 'Exclude%'
  AND p.post_title NOT LIKE 'Title prefix %'
GROUP BY p.ID, p.post_title
HAVING SUM(term.name IN ('Uncategorized', 'My category 1', 'My category 2')) = 0;

SELECT ID, post_title, CONCAT('Title prefix ', post_title) AS proposed
FROM rename_candidates ORDER BY ID;
```

After checking the preview and taking a backup, update only rows whose titles still match the preview.

```sql
UPDATE wp_posts AS p
JOIN rename_candidates AS c ON c.ID = p.ID
SET p.post_title = CONCAT('Title prefix ', c.post_title)
WHERE BINARY p.post_title = BINARY c.post_title;
```

This direct update bypasses WordPress hooks, revisions and cache invalidation. It leaves slugs unchanged and won’t notice a category change since the preview. Use `wp_update_post` when those side effects matter.
