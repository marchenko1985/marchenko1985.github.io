# Preparing PHP page titles for translation with gettext

Mark a complete phrase for translation and leave a placeholder for the variable part. Concatenating a translated prefix with a page title forces every language to use the same word order.

With the PHP gettext extension and a Russian UTF-8 locale installed on a Unix host, put the catalog beside the application under `locale/ru_RU/LC_MESSAGES/`. In [Poedit](https://poedit.net/), extract strings marked with `_()`, translate them in `default.po` and compile `default.mo`. The domain name must match the filename without its extension.

```php
<?php
if (setlocale(LC_MESSAGES, 'ru_RU.UTF-8', 'ru_RU.utf8') === false) {
    throw new RuntimeException('Russian locale is unavailable');
}
bindtextdomain('default', __DIR__ . '/locale');
bind_textdomain_codeset('default', 'UTF-8');
textdomain('default');

$pagetitle = 'Reports';
$heading = sprintf(_('Header for page %s'), $pagetitle);
?>
<h1><?= htmlspecialchars($heading, ENT_QUOTES, 'UTF-8') ?></h1>
```

If the English text still appears, check the selected locale, the domain, the compiled catalog and the exact source string, including spaces and punctuation. `_()` is an alias of [gettext](https://www.php.net/manual/en/function.gettext.php). It returns the original message when no translation matches.
