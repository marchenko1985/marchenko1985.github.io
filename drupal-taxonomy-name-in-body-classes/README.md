# Add a Drupal body class from a category path alias

In the Drupal 6 PHPTemplate theme I added this to `phptemplate_preprocess_page` in `template.php`. The alias `category/Web Design/news` gives `taxonomy-web-design`. This depends on the alias convention. Renaming the term without changing its alias leaves the class unchanged.

```php
$path = drupal_get_path_alias($_GET['q']);
if(strpos($path, 'category/') === 0) {
    $path = explode('/', $path);
    if(isset($path[1]) && $path[1] !== '') {
        $taxonomy_name = $path[1];
        $taxonomy_name = strtolower(preg_replace('/[^a-zA-Z0-9_-]+/', '-', $taxonomy_name));
        $taxonomy_name = 'taxonomy-' . $taxonomy_name;
        $vars['body_classes'] .= ' ' . $taxonomy_name;
    }
}
```

The character filter only keeps ASCII letters, digits, underscores and hyphens. Use a stable term ID when translated aliases need to share a style.
