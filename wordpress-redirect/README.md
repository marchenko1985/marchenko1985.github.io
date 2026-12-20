# Redirect visitors who aren’t assigned to a WordPress task

My task posts were in the `task` category. A custom field named `Author` held the assigned user’s login, separate from the WordPress post author. In the original rule an empty assignment meant anyone could view the task.

```php
add_action('template_redirect', function () {
    if (!is_single() || !in_category('task')) return;
    $assigned = get_post_meta(get_queried_object_id(), 'Author', true);
    if ($assigned === '' || current_user_can('manage_options')) return;

    $user = wp_get_current_user();
    if ($user->exists() && $user->user_login === $assigned) return;

    wp_safe_redirect(home_url('/notallowed/'));
    exit;
});
```

The first version exempted a login named `admin`. The revision uses a capability and assumes `/notallowed/` is a separate page. This changes single-post navigation only. It doesn’t secure the task in feeds, archives, REST responses or caches.
