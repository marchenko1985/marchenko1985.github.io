# Why moving the Drupal 6 comment form per node changed other pages

I wanted sticky nodes to link to a separate comment form and other nodes to show it below the article. My first attempt in `template.php` used this setting.

```php
// THEME_preprocess_node
function test_preprocess_node(&$vars, $hook) {
    variable_set('comment_form_location_' . $vars['node']->type, $vars['node']->sticky ? COMMENT_FORM_SEPARATE_PAGE : COMMENT_FORM_BELOW );
}
```

The key contains the content type, so `variable_set` persists a change for every node of that type. Two page requests can overwrite each other. Avoid writing configuration from a theme preprocess function.

I then called `comment_render($vars['node'])` to expose the comments to the node template and set `$vars['node']->comment = 0` to prevent duplicate output in the page template. That also mutates the node. A safer design chooses a template region per request, renders the comments once and leaves both the saved setting and the node’s comment status alone.

[Original theme discussion](http://adaptivethemes.com/print-comments-anywhere-and-the-form-as-well)
