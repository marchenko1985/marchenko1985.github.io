# Process Drupal 6 nodes in batches with the Batch API

This internal module lists salon titles at `macbatch/geo`. The menu entry checks the administrator permission and calls one fixed function. My first version derived a callback from the URL, which could invoke unrelated functions.

## macbatch.info

```ini
name = "macbatch"
core = "6.x"
version = "6.x-1.0"
```

## macbatch.module

```php
<?php
function macbatch_menu() {
    return array(
        'macbatch/geo' => array(
            'title' => 'Batch',
            'page callback' => '_geo',
            'access arguments' => array('administer access control'),
            'type' => MENU_CALLBACK,
        )
    );
}

function _macbatch_finished($success, $results, $operations) {
    if ($success) {
        $message = count($results) .' processed.';
        $message .= theme('item_list', $results);
    }
    else {
        $error_operation = reset($operations);
        $message = t('An error occurred while processing %error_operation with arguments: @arguments', array('%error_operation' => $error_operation[0], '@arguments' => print_r($error_operation[1], TRUE)));
    }
    drupal_set_message($message);
}

function _macbatch_run(array $operations) {
    batch_set(array(
        'operations' => $operations,
        'finished' => '_macbatch_finished'
    ));
    batch_process('node');
}

function _geo() {
    // fill $operations array
    $operations = array();
    $q = db_query("SELECT nid FROM {node} WHERE type = 'salon'");
    while ($r = db_fetch_object($q)) {
        $operations[] = array('_geo_process', array($r->nid));
    }
    // and run batch on them
    _macbatch_run($operations);
}

// operation
function _geo_process($nid, &$context) {
    $node = node_load($nid);
    if (!$node) return;
    $context['results'][] = check_plain($node->title);
}
```

Each operation pairs a callback with its arguments. Pass only the node ID and load the node when the operation runs. The finished callback counts titles collected in `$context['results']`, so a node deleted during processing does not count. For large lists use a counter to avoid retaining every title. If an operation changes data, start it through a protected confirmation form.
