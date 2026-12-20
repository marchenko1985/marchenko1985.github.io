# Set the default Zend Framework 1 table adapter in application.ini

With the application’s database resource bootstrapped, `isDefaultTableAdapter` lets `Zend_Db_Table` models share the configured PDO connection. This example uses the [Sakila sample database](../northwind-for-mysql/README.md). Supply the credentials in local configuration.

```ini
resources.db.adapter = "PDO_MYSQL"
resources.db.params.host = "localhost"
resources.db.params.username = "<DB_USER>"
resources.db.params.password = "<DB_PASSWORD>"
resources.db.params.dbname = "sakila"
resources.db.isDefaultTableAdapter = true
```

Retrieve the adapter after bootstrap.

```php
$db = Zend_Db_Table::getDefaultAdapter();
```
