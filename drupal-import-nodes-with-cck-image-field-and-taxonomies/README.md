# Import Drupal 6 products with a CCK image and taxonomy terms

I staged the photos in `panstar` under Drupal’s files directory. The important step was to combine FileField and ImageField validators and store the resulting file record in `field_photo`. A filename alone lacks the file ID.

This was a one-off CLI import on a trusted copy of the site. Set the bootstrap path, author ID, field names and vocabulary and term IDs for the target database. Keep a backup of the source images outside the staging directory.

```php
<?php
if (PHP_SAPI !== 'cli' || !chdir('/path/to/drupal')) {
    exit(1);
}
require_once './includes/bootstrap.inc';
drupal_bootstrap(DRUPAL_BOOTSTRAP_FULL);

// title, filename, manufacturer, country, width, depth, height
$items = array();
$items[] = array('Malta sofa and armchair', 'mjagkaja_mebel_kyrier.com.ua_malta_maltadiv.jpg', 18, 28, 0, 0, 0);
$items[] = array('Accord corner sofa', 'mjagkaja_mebel_mebus_acord_ug_26_1.jpg', 18, 28, 0, 0, 0);
$items[] = array('Savanna sofa and armchair', 'mjagkaja_mebel_kyrier.com.ua_savanna_savdiv.jpg', 18, 28, 0, 0, 0);

foreach($items as $item) {
    $node = new StdClass();
    $node->type = 'product';
    $node->uid = 16;
    $node->title = $item[0];
    $node->promote = 1;

    // Zero means unknown in the source data.
    $node->field_width[0]['value'] = $item[4] == 0 ? '' : $item[4];
    $node->field_depth[0]['value'] = $item[5] == 0 ? '' : $item[5];
    $node->field_height[0]['value'] = $item[6] == 0 ? '' : $item[6];

    $image = file_directory_path() . '/panstar/' . $item[1];
    $field = content_fields('field_photo', 'product');
    // Load up the appropriate validators
    $validators = array_merge(filefield_widget_upload_validators($field), imagefield_widget_upload_validators($field));
    // Store file path.
    $files_path = filefield_widget_file_path($field);
    $file = field_file_save_file($image, $validators, $files_path, FILE_EXISTS_RENAME);
    if (!$file) {
        throw new RuntimeException('Could not import ' . $image);
    }
    // put the file into node image field.
    $node->field_photo = array( 0 => $file);

    /////// TAXONOMIES ///////////////////////////////////////
    $node->taxonomy[1] = $item[2]; // manufacturer
    $node->taxonomy[2] = 26; // style
    $node->taxonomy[3] = $item[3]; // country
    $node->taxonomy[4] = 163; // type
    $node->taxonomy[5] = 164; // category

    // save node
    node_save($node);

    echo $node->nid, PHP_EOL;
}
```

I changed the collision policy to rename and stop on a failed file save. Earlier rows remain saved. Rerunning the script creates duplicates unless you check a stable product identifier first.
