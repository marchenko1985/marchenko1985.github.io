# Display two custom WordPress taxonomies on a post

I used `notetype` and `customer` so a post could be classified by both its subject and the client. Each taxonomy was hierarchical, which gave me separate category-style controls.

![Note type and customer controls in the WordPress editor](19.png)

Register both in `functions.php`.

```php
add_action('init', function () {
    register_taxonomy('notetype', 'post', ['label' => 'Note type', 'hierarchical' => true]);
    register_taxonomy('customer', 'post', ['label' => 'Customer', 'hierarchical' => true]);
});
```

In the `single.php` loop, use the taxonomy of the returned term when building its link. The count belongs to the term across posts.

```php
foreach (['notetype', 'customer'] as $taxonomy) {
    $terms = wp_get_post_terms(get_the_ID(), $taxonomy);
    if (is_wp_error($terms) || !$terms) continue;
    echo '<ul>';
    foreach ($terms as $term) {
        $url = get_term_link($term);
        if (is_wp_error($url)) continue;
        printf('<li><a href="%s">%s (%d)</a></li>',
            esc_url($url), esc_html($term->name), $term->count);
    }
    echo '</ul>';
}
```
