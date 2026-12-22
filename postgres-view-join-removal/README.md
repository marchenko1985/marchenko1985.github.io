# Can PostgreSQL skip a join hidden inside a view?

A store view exposes the book and its author. A caller wants only book names. Does using the shared view still cost a lookup in authors for every book?

Here is the experiment with temporary tables. Run all statements in one fresh session. I left out the original foreign key so we can remove the unique constraint for the final test.

```sql
CREATE TEMP TABLE authors (id int PRIMARY KEY, name text);
CREATE TEMP TABLE books (id int PRIMARY KEY, name text, author_id int);
CREATE TEMP VIEW store AS
SELECT b.*, a.name AS author
FROM books b LEFT JOIN authors a ON a.id = b.author_id;

INSERT INTO authors VALUES (1,'Ada'), (2,'Sam');
INSERT INTO books VALUES (1,'A',1), (2,'B',1), (3,'C',2);
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) SELECT * FROM store;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF) SELECT name FROM store;
ALTER TABLE authors DROP CONSTRAINT authors_pkey;
INSERT INTO authors VALUES (1,'Another Ada');
SELECT name FROM store ORDER BY name;
```

On PostgreSQL 16.4 the first plan started with a Hash Left Join. The second contained only a sequential scan on books. PostgreSQL could prove that the join could neither remove a book nor produce two rows for it.

The LEFT JOIN preserves books without an author. The primary key on authors.id guarantees at most one matching author. With both properties and no reference to author fields, the join contributes nothing observable.

After dropping the primary key and inserting a second author with ID 1, the last query returned A, A, B, B, C. Even though we never selected an author column, skipping the join would now produce the wrong number of rows. Try the second EXPLAIN again before closing the session.

Selecting fewer columns can remove work deeper in a view. Check the plan for the projection the application actually sends. An ORM loading the whole view and discarding fields later still asked PostgreSQL for the author.
