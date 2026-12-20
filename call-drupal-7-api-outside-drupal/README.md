# Bootstrap Drupal 7 from a standalone PHP script

I needed the current Drupal session in a separate script. With the file in the Drupal root, load `bootstrap.inc` and perform a full bootstrap before checking `$user->uid`. An anonymous session has UID zero.

```php
<?php
define('DRUPAL_ROOT', __DIR__);
chdir(DRUPAL_ROOT);
require_once DRUPAL_ROOT . '/includes/bootstrap.inc';
drupal_bootstrap(DRUPAL_BOOTSTRAP_FULL);

global $user;
print $user->uid ? 'Logged in' : 'Logged out';
```

My original test also set `field_last_check_result` to 20 on node 2. Keep that write in an authorized form submission with CSRF protection. A session check alone doesn’t grant permission to edit the node. This fragment assumes a non-translatable field.

```php
$node = node_load(2);
if ($node && node_access('update', $node)) {
    $field = field_info_field('field_last_check_result');
    if ($field && field_access('edit', $field, 'node', $node)) {
        $node->field_last_check_result[LANGUAGE_NONE][0]['value'] = 20;
        node_save($node);
    }
}
```

[Original Drupal 7 node update reference](http://www.group42.ca/creating_and_updating_nodes_programmatically_in_drupal_7)
