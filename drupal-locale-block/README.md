# Fixing the Drupal language switcher when a node is the front page

In this older Drupal installation the locale block lost the node's translation links on the home page. It replaced the node path with `<front>` whenever `drupal_is_front_page()` was true.

The workaround in `modules/locale/locale.module` kept the actual path for a node, even when it was the front page.

```php
$path = drupal_is_front_page() && arg(0) != 'node' ? '<front>' : $_GET['q'];
```

Check the same translated node at both its direct URL and the site root. Both should offer the same translations. This was a core patch for the old procedural API. A core update could overwrite it.
