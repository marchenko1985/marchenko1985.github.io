# Recalculate a seller’s company prices from Drupal 6 product nodes

Registration through the seller path assigned a role with Auto Assign Role. Rules created one company profile per seller. Sellers could edit that node but couldn’t create or delete it. Different roles needed different profiles, so I didn’t use Content Profile for this site.

The company’s minimum, average and maximum prices came from its author’s published products. I called the profile “about company” in my notes. Its machine name in the code was `company`. Joining on both `nid` and `vid` prevents older revisions from contributing to the calculation.

```ini
name = Sync company prices
description = Recalculate company prices after a product changes
package = Custom
core = 6.x
```

**sync_company_prices.module**

```php
<?php
// registering our custom action (will be shown when configuring rules)
function sync_company_prices_rules_action_info() {
    return array(
    'sync_company_prices_action' => array(
        'label' => t('Sync company prices'),
        'arguments' => array( // action will receive product node and its author
        'node' => array('type' => 'node', 'label' => t('Content')),
        'author' => array('type' => 'user', 'label' => t('User, which is set as author')),
        ),
        'module' => 'Node',
    ),
    );
}

// custom action
function sync_company_prices_action($node, $author) {
    // step 1. retrieve node id of company node
    $nid = db_result(db_query("SELECT nid FROM {node} WHERE type = 'company' AND uid = %d LIMIT 1", $author->uid));

    // if there is such node - we will update its prices
    if($nid) {
        // fetch price min, avg, max from company products
        // selecting prices from published products by user id
        $prices = db_fetch_object(db_query("
        SELECT
            MAX({content_type_product}.field_price_value) AS price_max,
            AVG({content_type_product}.field_price_value) AS price_avg,
            MIN({content_type_product}.field_price_value) AS price_min
        FROM {node}
        LEFT JOIN {content_type_product} ON
            {node}.nid = {content_type_product}.nid AND
            {node}.vid = {content_type_product}.vid
        WHERE
            {node}.type = 'product' AND
            {node}.status = 1 AND
            {node}.uid = %d
        ", $author->uid));

        // load node, change its prices and save it
        $company_node = node_load($nid);
        $company_node->field_price_min[0]['value'] = $prices->price_min;
        $company_node->field_price_avg[0]['value'] = $prices->price_avg;
        $company_node->field_price_max[0]['value'] = $prices->price_max;
        node_save($company_node);
    }

    return array('node' => $node);
}

// altering company node form - hiding prices fields
function sync_company_prices_form_alter(&$form, $form_state, $form_id) {
    if($form_id == 'company_node_form') {
        // hide price fields, they will be calculated by rules
        $form['field_price_min']['#type'] = 'value';
        $form['field_price_avg']['#type'] = 'value';
        $form['field_price_max']['#type'] = 'value';
    }
}
?>
```

Run the Rules action after a product is saved or removed, once the query can see the change. Include unpublishing. When ownership changes, recalculate both sellers. If the last product disappears, the aggregates are null, so decide whether the profile should show empty prices.

The query assumes one company per seller and a single-valued CCK field in `content_type_product`. Check those storage assumptions before reusing it.

![Rules action configuration](112.png)

![Company price synchronization rule](24.png)
