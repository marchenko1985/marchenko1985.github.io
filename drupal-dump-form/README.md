# Identify a Drupal form before altering it

In a local Drupal module I used `hook_form_alter` to discover the form ID and the top-level keys. Replace `mymodule` with the module’s machine name. A page can build several forms, so narrow the hook to the intended ID before changing anything.

```php
function mymodule_form_alter(&$form, &$form_state, $form_id) {
    drupal_set_message(check_plain($form_id . ': ' . implode(', ', array_keys($form))));
}
```

The original dumped the whole form, including hidden values. This Drupal 7 diagnostic lists keys only. Remove it after debugging.

[Original Drupal reference](https://www.drupal.org/node/651106)
