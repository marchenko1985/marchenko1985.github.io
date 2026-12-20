# Sakila as a MySQL sample database for practicing joins

I went looking for a MySQL equivalent of Northwind. [Sakila](https://dev.mysql.com/doc/sakila/en/) serves the same purpose with a DVD rental schema. To find the title behind a rental, follow `rental.inventory_id` to a physical copy and then `inventory.film_id` to the film.

Import `sakila-schema.sql` before `sakila-data.sql` from the [sample database ZIP](https://downloads.mysql.com/docs/sakila-db.zip) in a disposable instance. The schema script can replace an existing Sakila database.
