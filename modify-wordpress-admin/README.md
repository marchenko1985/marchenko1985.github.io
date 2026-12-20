# Hide WordPress dashboard panels, menu items and editor boxes

I wanted a simpler admin screen for a small site. Each screen uses a different hook. Dashboard widgets live in `wp_dashboard_setup`, menu entries in `admin_menu` and classic editor panels in `add_meta_boxes`. The list tables have their own column filters.

This revision uses menu slugs because comparing the first word of translated labels failed for multiword names. The old dashboard IDs vary by WordPress release. These changes affect everyone who loads the code and only change visibility. Use capabilities to control access.

```php
function remove_dashboard_widgets(){
  global $wp_meta_boxes;
  unset($wp_meta_boxes['dashboard']['normal']['core']['dashboard_plugins']);
  unset($wp_meta_boxes['dashboard']['normal']['core']['dashboard_recent_comments']);
  unset($wp_meta_boxes['dashboard']['side']['core']['dashboard_primary']);
  unset($wp_meta_boxes['dashboard']['normal']['core']['dashboard_incoming_links']);
  unset($wp_meta_boxes['dashboard']['normal']['core']['dashboard_right_now']);
  unset($wp_meta_boxes['dashboard']['side']['core']['dashboard_secondary']);
}
add_action('wp_dashboard_setup', 'remove_dashboard_widgets');

function remove_menu_items() {
    foreach (array('link-manager.php', 'edit-comments.php', 'upload.php',
                   'tools.php', 'users.php') as $slug) {
        remove_menu_page($slug);
    }
}
add_action('admin_menu', 'remove_menu_items', 99);

function customize_meta_boxes() {
  /* Removes meta boxes from Posts */
  remove_meta_box('postcustom','post','normal');
  remove_meta_box('trackbacksdiv','post','normal');
  remove_meta_box('commentstatusdiv','post','normal');
  remove_meta_box('commentsdiv','post','normal');
  remove_meta_box('authordiv','post','normal');
  remove_meta_box('revisionsdiv','post','normal');
  //remove_meta_box('tagsdiv-post_tag','post','normal');
  remove_meta_box('postexcerpt','post','normal');
  /* Removes meta boxes from pages */
  remove_meta_box('postcustom','page','normal');
  remove_meta_box('trackbacksdiv','page','normal');
  remove_meta_box('commentstatusdiv','page','normal');
  remove_meta_box('commentsdiv','page','normal');
  remove_meta_box('authordiv','page','normal');
  remove_meta_box('revisionsdiv','page','normal');

}
add_action('add_meta_boxes','customize_meta_boxes');

function custom_post_columns($defaults) {
  unset($defaults['comments']);
  unset($defaults['author']);
  return $defaults;
}
add_filter('manage_posts_columns', 'custom_post_columns');

function custom_pages_columns($defaults) {
  unset($defaults['comments']);
  unset($defaults['author']);
  return $defaults;
}
add_filter('manage_pages_columns', 'custom_pages_columns');
```
