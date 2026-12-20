# Map a MySQL customer table to forms in Zend Framework 1

I adapted the [Zend Framework quick start](http://framework.zend.com/manual/en/learning.quickstart.intro.html) to a customer table. The useful separation was between the table gateway, the PHP object and the mapper. Only the mapper needs to know that `firstName` becomes `first_name`.

## Schema and scaffolding

```sql
CREATE TABLE customer (
    id int(11) NOT NULL AUTO_INCREMENT,
    first_name varchar(100) NOT NULL,
    last_name varchar(100) NOT NULL,
    age int(3) NOT NULL,
    email varchar(100) NOT NULL,
    active int(1) NOT NULL,
    PRIMARY KEY (id)
) ENGINE=MyISAM DEFAULT CHARSET=utf8;
```

Generate the models

```bash
zf create db-table Customer customer
zf create model CustomerMapper
zf create model Customer
```

Generate the controller and actions

```bash
zf create controller Customer
zf create action list Customer
zf create action view Customer
zf create action create Customer
zf create action edit Customer
zf create action delete Customer
```

Generate the shared form

```bash
zf create form customerForm
```

Use the [default table adapter configuration](../zend-application-ini-database-connection/README.md) with database `simplecrud_zf`. The schema and `zf` commands above reflect the historical MySQL and Zend versions.

## What decides between insert and update

`Application_Model_CustomerMapper::save` builds the column array from getters. A new object has a null ID, so the mapper omits the key and saves the generated ID back to the same object.

```php
if (null === ($id = $customer->getId())) {
            unset($data['id']);
            $id = $this->getDbTable()->insert($data);
            $customer->setId($id);
        } else {
            $this->getDbTable()->update($data, array('id = ?' => $id));
        }
```

`find` maps a single row back to a customer and returns null if there’s no match. `fetchAll` builds the list. The edit form carries the ID in a hidden field, while the create action leaves it unset. A hidden field is editable by the client, so check access to the selected customer before saving.

The [model, mapper, form, controller and views](customer-example.txt) are historical file excerpts. I removed the original GET delete action and its link. Any write needs authorization and CSRF protection before this example can be exposed to users.
