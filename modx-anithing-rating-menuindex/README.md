# Deriving MODX menu order from an Anything Rating score

For documents using template 7, I wanted a higher score to appear earlier in a menu sorted by ascending `menuindex`. The original mapping gave a document with template variable 31 set to 1 an index of 1. Otherwise the index was the absolute difference between its score and 99.

Preview the calculation before changing any rows. These table names and IDs belong to the original installation.

```sql
SELECT c.id, c.menuindex AS old_index,
       CASE WHEN CAST(v.value AS SIGNED) = 1 THEN 1
            ELSE ABS(99 - CAST(COALESCE(r.rating, 0) AS SIGNED))
       END AS new_index
FROM modx_site_content AS c
LEFT JOIN modx_site_tmplvar_contentvalues AS v
  ON v.contentid = c.id AND v.tmplvarid = 31
LEFT JOIN modx_atRating_grpsalon AS r ON r.rating_id = c.id
WHERE c.template = 7
ORDER BY new_index, c.id;
```

Check for duplicate document IDs before updating. A score of 99 gives index 0 and comes before a flagged document. Scores above 99 reverse the ordering again. A missing score gives index 99.

The original outer join could update documents outside template 7 with a null index. Scope the write itself to the template.

```sql
UPDATE modx_site_content AS c
LEFT JOIN modx_site_tmplvar_contentvalues AS v
  ON v.contentid = c.id AND v.tmplvarid = 31
LEFT JOIN modx_atRating_grpsalon AS r ON r.rating_id = c.id
SET c.menuindex = CASE WHEN CAST(v.value AS SIGNED) = 1 THEN 1
                       ELSE ABS(99 - CAST(COALESCE(r.rating, 0) AS SIGNED))
                  END
WHERE c.template = 7;
```
