# Printing aligned tables in a PHP terminal with Console_Table

The PEAR package [Console_Table](https://pear.php.net/package/Console_Table/) calculates column widths for you. Use `addRow()` as records arrive or `addData()` when you already have an array of rows. In this example, PEAR's directory must be on PHP's `include_path` so `require_once` can find the class.

```php
<?php
require_once 'Console/Table.php';

$tbl = new Console_Table();
$tbl->setHeaders(
    array('Language', 'Year')
);
$tbl->addRow(array('PHP', 1994));
$tbl->addRow(array('C',   1970));
$tbl->addRow(array('C++', 1983));

echo $tbl->getTable();

$tbl = new Console_Table();
$tbl->setHeaders(
    array('Language', 'Year')
);
$tbl->addData(
    array(
        array('PHP', 1994),
        array('C',   1970),
        array('C++', 1983)
    )
);
echo $tbl->getTable();
```

Each call to `getTable()` returns the same text. Running both examples prints the table twice.

```
+----------+------+
| Language | Year |
+----------+------+
| PHP      | 1994 |
| C        | 1970 |
| C++      | 1983 |
+----------+------+
```
