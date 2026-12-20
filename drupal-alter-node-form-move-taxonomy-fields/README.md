# Move Drupal 6 taxonomy controls without losing submitted values

On the product form I needed two vocabularies before the main fields and three more before the dimensions and gallery. Setting a weight inside the taxonomy fieldset only reorders its children.

The first version moved the controls to the top level and tried to copy values back in a submit handler. That helper received the form instead of the form state. It could also run after the node had been saved. Set `#parents` on the moved element to keep its submitted value in the original location.

```php
function product_form_move_fields_form_alter(&$form, $form_state, $form_id) {
    if ($form_id !== 'product_node_form') return;
    foreach (array(1 => 2, 2 => 2, 3 => 2, 4 => -3, 5 => -3) as $vid => $weight) {
        if (!isset($form['taxonomy'][$vid])) continue;
        $field = $form['taxonomy'][$vid];
        $field['#parents'] = array('taxonomy', $vid);
        $field['#weight'] = $weight;
        $form['tax' . $vid] = $field;
        unset($form['taxonomy'][$vid]);
    }
    $form['field_width']['#weight'] = 7;
    $form['field_height']['#weight'] = 8;
    $form['field_depth']['#weight'] = 9;
    $form['field_gallery']['#weight'] = 10;
}
```

These IDs and keys belong to my product type. Inspect the built form before adapting them. The important check is to edit an existing product, change a term, save and reopen it. A correctly positioned control alone doesn’t show that the term persisted.
