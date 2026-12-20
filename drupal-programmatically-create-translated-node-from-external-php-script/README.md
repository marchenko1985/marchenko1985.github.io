# Link a Drupal 6 product to its translation from a PHP import

Drupal’s translation set ID (`tnid`) is the original node ID. I had to save the Russian product twice. The first save allocated its `nid` and the second made it a member of its own translation set.

Run the importer from the command line with the correct site root and author ID. Enable Russian and English and translation support for the product content type. The titles and bodies below stand in for translated content.

```php
<?php
if (PHP_SAPI !== 'cli' || !chdir('/path/to/drupal')) {
    exit(1);
}
require_once './includes/bootstrap.inc';
drupal_bootstrap(DRUPAL_BOOTSTRAP_FULL);

$authorId = 16; // Example site user.
// Create node in default language
$node = new StdClass();
$node->type = 'product';
$node->uid = $authorId;
$node->title = 'Product 4 title ru';
$node->body = 'Product 4 body ru';

$node->promote = 1;
$node->language = 'ru';

// add CCK field data
$node->field_code[0]['value'] = 'code for product 4 ru';

// save node
node_save($node);

// modify node:tnid - used by i18n
$tnid = $node->nid;
$node->tnid = $tnid;
node_save($node);

// create translation
$node = new StdClass();
$node->type = 'product';
$node->uid = $authorId;
$node->title = 'Product 4 title en';
$node->body = 'Product 4 body en';
$node->promote = 1;
$node->language = 'en';
$node->field_code[0]['value'] = 'code for product 4 en';
$node->tnid = $tnid;
node_save($node);
```

Check that the English node has its own `nid` and that both nodes have the same `tnid`. Reusing the first node object with its existing `nid` would update the original.
