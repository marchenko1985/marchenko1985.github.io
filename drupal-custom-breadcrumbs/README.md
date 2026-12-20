# Build a Drupal 6 breadcrumb from a district and its parent city

A driving school node referenced a district in vocabulary 3. The listing routes needed both the district and its parent city. I used the first assigned district and the first parent, so a site with multiple parents needs an explicit choice of path.

```php
function mydrive_preprocess_page(&$variables) {
    if (empty($variables['node']->type)) return;
    $node = $variables['node'];
    $variables['template_files'][] = 'page-node-' . $node->type;
    if ($node->type !== 'autoschool') return;

    $links = array(l(t('Home'), '<front>'), l(t('Driving schools'), 'ca'));
    foreach (taxonomy_node_get_terms_by_vocabulary($node, 3) as $district) {
        $parents = taxonomy_get_parents($district->tid);
        $city = reset($parents);
        if ($city) {
            $path = 'ca/' . $city->tid;
            $links[] = l($city->name, $path);
            $links[] = l($district->name, $path . '/' . $district->tid);
        }
        break;
    }
    $links[] = check_plain($node->title);
    $variables['breadcrumb'] = theme('breadcrumb', $links);
}
```

The original used a site-specific `get_cached_regions_terms()` helper. This version uses Drupal’s taxonomy functions and falls back to the listing and node title if the relationship is missing.
