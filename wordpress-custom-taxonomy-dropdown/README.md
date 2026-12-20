# Show one taxonomy choice in the classic WordPress editor

I wanted a dropdown for a hierarchical taxonomy. Keep the original checkboxes in the form so WordPress still handles saving. The select mirrors their state. This is a UI constraint only. Imports and API calls can still assign multiple terms.

## functions.php

```php
function register_my_taxonomies() {
    register_taxonomy('priority', 'post', array(
        'label' => 'My taxonomy',
        'hierarchical' => true,
    ));
}
add_action('init', 'register_my_taxonomies', 0 );
function my_admin_scripts() {
    wp_register_script('my_admin_scripts', get_bloginfo('template_url') . '/my_admin_scripts.js', array('jquery'));
    wp_enqueue_script('my_admin_scripts');
}
add_action('admin_enqueue_scripts', 'my_admin_scripts');
```

## my_admin_scripts.js

The taxonomy slug must match the registration. My first sample registered `mytaxname` but looked for `priority`. It also compared a boolean checked flag with the selected ID, so choosing term 1 could leave a previous term checked.

```js
jQuery(function ($) {
  function makeDropdown(name) {
    var panel = $('#taxonomy-' + name)
    var boxes = panel.find('#' + name + 'checklist input:checkbox')
    if (!boxes.length || boxes.filter(':checked').length > 1) return

    var select = $('<select>').attr('aria-label', name)
    select.append($('<option>').val('').text('None'))
    boxes.each(function () {
      var label = $(this).closest('label').text().trim()
      select.append($('<option>').val(this.value).text(label).prop('selected', this.checked))
    })
    select.on('change', function () {
      var id = this.value
      boxes.each(function () {
        this.checked = this.value === id
      })
    })
    select.insertAfter(panel)
    panel.hide()
  }
  makeDropdown('priority')
  makeDropdown('relevance')
})
```

The second call works if `relevance` is registered separately. If an existing post has several terms, leave its checklist visible so the editor can decide which to keep. This revision uses jQuery 1.7 or later.
