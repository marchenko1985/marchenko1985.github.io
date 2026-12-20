# Rendering different block regions for Drupal 6 pages and stories

I wanted blocks above a page node to be independent of the ones above a story. In Drupal 6, declaring regions in the theme's `.info` file makes them available for block assignment. A node template still needs the rendered region passed to it.

```ini
regions[left] = Left sidebar
regions[right] = Right sidebar
regions[content] = Content
regions[header] = Header
regions[footer] = Footer
regions[pageright] = Page right
regions[pagetop] = Page top
regions[pagebottom] = Page bottom
regions[pageleft] = Page left
regions[storyright] = Story right
regions[storytop] = Story top
regions[storybottom] = Story bottom
regions[storyleft] = Story left
```

In `template.php` replace `THEMENAME` with the theme's machine name. Pass both node types the same template variable and select the region in one place.

```php
function THEMENAME_preprocess_node(&$variables) {
    $type = $variables['node']->type;
    if ($type == 'page' || $type == 'story') {
        $variables['top_blocks'] = theme('blocks', $type . 'top');
    }
}
```

In both `node-page.tpl.php` and `node-story.tpl.php`, omit the wrapper when the region is empty.

```php
<?php if (!empty($top_blocks)): ?>
  <div class="top-blocks"><?php print $top_blocks; ?></div>
<?php endif; ?>
```

Clear the theme registry after changing templates and assign a different block to each top region. On a listing this code runs for each node, so check teaser output too. These hooks and template names are specific to [Drupal 6 theming](https://www.drupal.org/node/587366).
