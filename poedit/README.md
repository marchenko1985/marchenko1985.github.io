# Translate PHP strings with Poedit and gettext

My test was a single `_("Hello world")` in `index.php`. Poedit extracts the source string into an editable `.po` catalog. PHP reads the compiled `.mo` file. Editing the translation alone won’t change the output until that file is rebuilt.

## Match the domain, locale and directory

The original helper mapped `ru` to `ru_RU` and unknown languages to `en_US`. It tried several system-specific UTF-8 spellings. For a standalone test, check the actual return value of `setlocale` before debugging the catalog.

```php
<?php
$locale = ($_GET['lang'] ?? 'en') === 'ru' ? 'ru_RU' : 'en_US';
if (setlocale(LC_MESSAGES, $locale . '.UTF-8', $locale . '.utf8') === false) {
    throw new RuntimeException('Locale unavailable: ' . $locale);
}
bindtextdomain('messages', __DIR__ . '/locale');
bind_textdomain_codeset('messages', 'UTF-8');
textdomain('messages');
echo _('Hello world');
```

This assumes a Unix installation with PHP gettext and the selected locale installed. `setlocale(LC_MESSAGES, 0)` reports the active message locale. My original test expected the spelling `ru_RU.utf8`. A different system can return another spelling.

In Poedit I created a catalog, selected the source path and configured `_` as a keyword.

![Catalog settings](16.png)

![Source extraction configuration](21.png)

I saved the catalog as `locale/ru/LC_MESSAGES/messages.po` and scanned the PHP files. The `ru` directory relies on language fallback. Use `locale/ru_RU/LC_MESSAGES/` for a region-specific catalog.

![Saving the translation catalog](3.png)

![Extracted message in Poedit](4.png)

With the compiled `messages.mo` in place, the Russian test should display `Привет мир`.

## WordPress plugin catalogs

In my plugin project the search path needed to include `.` and the keywords needed to include `__` and `_e`. Check that Poedit retained the path after saving.

![Plugin catalog settings](po1.png)

![Plugin source paths](po2.png)

![WordPress translation keywords](po3.png)

The filename uses the text domain followed by the locale. For `my_plugin`, the original layout placed `my_plugin-ru_RU.mo` alongside the main plugin file. The domain must match in both the loader and every translation call.

```php
add_action('init', function () {
    load_plugin_textdomain('my_plugin', false, dirname(plugin_basename(__FILE__)));
});

// In the plugin view
_e('Save', 'my_plugin');
```

[WordPress internationalization reference](https://developer.wordpress.org/plugins/internationalization/)
