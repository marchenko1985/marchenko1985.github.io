# Render a teaser differently in a Drupal 6 node template

In PHPTemplate, `node-story.tpl.php` and `node-page.tpl.php` select the content type. Inside either template, `$teaser` tells you which representation Drupal requested. A taxonomy listing can request a teaser. The full branch also runs in other contexts, including previews.

```php
<?php if ($teaser): ?>
    <div class="summary"><?php print $content; ?></div>
<?php else: ?>
    <div class="full"><?php print $content; ?></div>
<?php endif; ?>
```

To suggest a template for a particular node, add its ID in `template.php`. For node 42 this adds `node-42.tpl.php`. Clear the theme registry after adding the file.

```php
function phptemplate_preprocess_node(&$vars) {
    $vars['template_files'][] = 'node-' . $vars['nid'];
}
```
