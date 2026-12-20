# Register a template file from a Drupal 6 module

The theme hook uses underscores, while the template filename uses hyphens. Register `moe_example` with template `moe-example` and Drupal passes the first argument to `moe-example.tpl.php` as `$some_data`. Clear the theme registry after adding a template.

**cust.info**

```ini
name = cust
description = cust
package = Other
core = 6.x
```

**cust.module**

```php
<?php
function cust_theme() {
    return array(
            'moe_example' => array(
                    'arguments' => array(
                        'some_data' => NULL,
                        ),
                    'template' => 'moe-example',
            ),
    );
}
?>
```

**moe-example.tpl.php**

```php
start<br />
<?php var_dump($some_data);?>
end<br />
```

Call the hook in `node.tpl.php`

```php
<?php echo 'xx';
print theme('moe_example', array(1,2,3));
?>
```

http://www.captaincodemonkey.com/blog/2010/12/26/drupal-6x-skeleton-module-with-tpl-file-example/

## Combine two templates on one route

The second module registers `catalog` as a callback. Its page always renders the catalog for visitors with `access content` and adds the form for users with `add items`. The original permission check used the singular `add item` and didn’t match the declared permission.

**catalog.info**

```ini
name = catalog
description = "custom catalog module."
core = 6.x
```

**catalog.module**

```php
<?php
//pull in our include file
module_load_include('inc', 'catalog');

function catalog_perm() {
    return array('add items');
}

//lets get some sweet sweet menu action going
function catalog_menu() {

    $items['catalog'] = array(
        'title' => 'My catalog example',
        'description' => t('My catalog example desc'),
        'page callback' => 'catalog_page', //
        'access callback' => 'user_access',
        'access arguments' => array('access content'), // or use hook_perm() to make your own
        'type' => MENU_CALLBACK,
    );
    return $items;
}

//function
function catalog_page() {
    $output = theme('catalog_catalog', _catalog_get_items());

    if(user_access('add items')) {
        $output = $output . theme('catalog_form');
    }
    return $output;
}

//hook_theme
function catalog_theme($existing, $type, $theme, $path) {
    return array(
        'catalog_catalog' => array(
            'arguments' => array('items' => NULL),
            'template' => 'catalog-catalog',
        ),
        'catalog_form' => array(
            'template' => 'catalog-form',
        ),
    );
}
```

**catalog.inc**

```php
<?php

/* Put any helper functions or other stuff you want in here */
function _catalog_get_items() {
    return array(
        array(
            'id' => 1,
            'name' => 'one'
        ),
        array(
            'id' => 2,
            'name' => 'two'
        )
    );
}

?>
```

**catalog-catalog.tpl.php**

```
hello from catalog-catalog.tpl.php
```

**catalog-form.tpl.php**

```
hello from catalog-form.tpl.php
```
