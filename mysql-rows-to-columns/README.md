# Pivot product properties into price and weight columns in MySQL

My join returned six rows, two per product. I wanted one row per product with separate price and weight columns. The first step is to decide whether a property can have several values for one product.

For a single value per property, use conditional aggregation. A missing property produces `NULL`. The left joins also keep products with no properties.

```sql
SELECT p.id, p.name,
       MAX(CASE WHEN k.name = 'price' THEN v.value END) AS price,
       MAX(CASE WHEN k.name = 'weight' THEN v.value END) AS weight
FROM products AS p
LEFT JOIN product_properties AS v ON v.product_id = p.id
LEFT JOIN properties AS k ON k.id = v.property_id
GROUP BY p.id, p.name
ORDER BY p.id;
```

| id | name | price | weight |
| --- | --- | --- | --- |
| 1 | prod1 | 11 | 22 |
| 2 | prod2 | 22 | 33 |
| 3 | prod3 | 33 | 44 |

My original MySQL query used `GROUP_CONCAT` with inner joins. To preserve multiple prices, replace the price expression above with this one.

```sql
GROUP_CONCAT(IF(k.name = 'price', v.value, NULL) ORDER BY v.id) AS price
```

`MAX` hides duplicates and compares text lexically when `value` is a string. For single-valued properties, a unique constraint on `(product_id, property_id)` makes the assumption explicit.
