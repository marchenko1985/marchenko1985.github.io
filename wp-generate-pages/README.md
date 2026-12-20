# Generate child pages for a local WordPress test site

I needed enough pages under one parent to test [random navigation links](../wordpress-widget-display-random-pages-by-parent/README.md). The original browser form accepted a parent ID and count, defaulting to five pages. It generated 100 words once and reused that text for every page.

This revision moves the write out of a public GET request. Run it only in a disposable local site with WordPress loaded, for example via `wp eval-file generate.php --user=admin`. Save the [original LoremIpsumGenerator class](lorem-ipsum-generator.txt) beside the script as `LoremIpsumGenerator.php`. The file includes Mathew Tinsley’s license.

```php
<?php
if (!defined('WP_CLI') || !WP_CLI || !current_user_can('publish_pages')) return;
require_once __DIR__ . '/LoremIpsumGenerator.php';
$parent = 0; // Set to a page ID for child pages.
$count = 5;
if ($parent && get_post_type($parent) !== 'page') WP_CLI::error('Unknown parent');
$content = '<h3>Auto generated page</h3>' . (new LoremIpsumGenerator())->getContent(100);

for ($i = 1; $i <= $count; $i++) {
    $id = wp_insert_post([
        'post_title' => "Page $i ($parent)",
        'post_content' => $content,
        'post_status' => 'publish',
        'post_type' => 'page',
        'post_parent' => $parent
    ], true);
    if (is_wp_error($id)) WP_CLI::error($id->get_error_message());
    WP_CLI::log("Created page $id");
}
```

A parent of zero creates top-level pages. Every run publishes another batch. Save the IDs printed before an error because those inserts have already happened.
