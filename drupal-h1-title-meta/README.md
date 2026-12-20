# Set a Drupal 6 page title, H1 and description independently

My site had game, book and web service reviews. I wanted the browser title to describe the page while the visible heading stayed short. I also wanted an “Add” link that depended on the current section and whether the visitor was signed in.

In `template.php`, keep the original title before changing `$vars['title']`. That was the reason my initial `phptemplate_preprocess_page` called the title-tag helper before the H1 helper. This shorter example keeps separate variables.

```php
function phptemplate_preprocess_page(&$vars) {
    global $user;
    $path = drupal_get_path_alias($_GET['q']);
    $sections = array('games' => 'game', 'books' => 'book', 'services' => 'service');
    $type = isset($vars['node']->type) ? $vars['node']->type : '';
    $original = $vars['title'];
    $vars['description_text'] = '';

    if (isset($sections[$path])) {
        $type = $sections[$path];
        $vars['title'] = ucfirst($path);
        $vars['head_title'] = $vars['title'] . ' and reviews';
    } elseif (in_array($type, $sections, true)) {
        $vars['head_title'] = $original . ' - ' . $type . ' reviews';
        if (isset($vars['node']->field_opinion[0]['value'])) {
            $text = strip_tags($vars['node']->field_opinion[0]['value']);
            $vars['description_text'] = mb_substr(trim($text), 0, 200, 'UTF-8');
        }
    }

    $target = in_array($type, $sections, true) ? 'node/add/' . $type : 'node/add';
    $vars['add_link'] = url($user->uid ? $target : 'user/register');
}
```

In `page.tpl.php` put the description in the head and the link in the body. Setting a variable alone won’t emit a meta tag.

```php
<?php if ($description_text !== ''): ?>
<meta name="description" content="<?php print check_plain($description_text); ?>">
<?php endif; ?>
```

```php
<a href="<?php print check_plain($add_link); ?>">Add a review</a>
```

My full version also matched taxonomy aliases, sending game categories and gaming platforms to the same submission form. Those aliases were site-specific. The [body class example](../../02/drupal-taxonomy-name-in-body-classes/README.md) shows the path convention. I dropped the generated keywords tag. The target form still needs its own access check.
