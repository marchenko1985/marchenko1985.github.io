# Load the same gettext catalogs in PHP on Ubuntu and Windows

I wanted to edit translations in Poedit and reuse them in plain PHP and Twig. On Ubuntu native gettext worked when the system locale was installed. On my Windows setup I could change the result only through **Control Panel → Region → Format**. Symfony’s MO loader worked on both because it read the catalog directly.

## Catalog layout

```text
locales/
├── de_DE
│   └── LC_MESSAGES
│       ├── messages.mo
│       └── messages.po
├── ru_RU
│   └── LC_MESSAGES
│       ├── messages.mo
│       └── messages.po
└── uk_UA
    └── LC_MESSAGES
        ├── messages.mo
        └── messages.po
```

The editable file is `messages.po`. Compile it to `messages.mo` under the locale’s `LC_MESSAGES` directory. A missing locale or domain mismatch can leave the original English string unchanged.

## Native gettext

On Ubuntu I installed the English, German, Ukrainian and Russian language packs. Check the return value of `setlocale` when debugging. These examples were command-line experiments. Locale and environment changes can affect other work in a shared process.

```php
<?php

$domain = 'messages';

bindtextdomain($domain, __DIR__ . '/locales'); // gettext will look for .mo files at: `./locales/$locale/LC_MESSAGES/$domain.mo`
//bind_textdomain_codeset($domain, 'UTF-8'); // optional if your encoding is utf
//textdomain($domain); // optional if `$domain == 'messages'`

foreach(['en_US', 'de_DE', 'uk_UA', 'ru_RU'] as $locale) {
    putenv('LANGUAGE=' . $locale);
    setlocale(LC_ALL, $locale . '.utf8');

    echo $locale . ': ' . gettext('Hello World!') . PHP_EOL;
}
```

My Windows comparison used the following code.

```php
<?php

// The only way I found to deal with windows is manually set locale at Control Panel \ Region \ Format
// by changin it to `German (Germany)` or `Ukrainian (Ukraine)` you can change output of script
// the only one nice thing is that changes apply immediatelly without reboots

bindtextdomain('messages', __DIR__ . '/locales');
//bind_textdomain_codeset($domain, 'UTF-8'); // seems to be optional if your encoding is utf
//textdomain($domain); // optional if `$domain == 'messages'`

echo gettext('Hello World!') . PHP_EOL;
```

## Load the catalog with Symfony Translation

```json
{
  "require": {
    "symfony/translation": "2.6.*",
    "symfony/config": "2.6.*"
  }
}
```

```php
<?php
use Symfony\Component\Translation\Loader\MoFileLoader;
use Symfony\Component\Translation\Translator;

require_once 'vendor/autoload.php';

$domain = 'messages';

foreach(['en_US', 'de_DE', 'uk_UA', 'ru_RU'] as $locale) {

    $translator = new Translator( $locale );
    $translator->addLoader( $domain, new MoFileLoader());
    $translator->addResource( $domain, __DIR__ . '/locales/' . $locale . '/LC_MESSAGES/' . $domain . '.mo', $locale );

    echo $locale . ': ' . $translator->trans('Hello World!') . PHP_EOL;

}
```

## Twig with the Symfony bridge

```json
{
  "require": {
    "twig/twig": "1.16.*",
    "symfony/translation": "2.6.*",
    "symfony/config": "2.6.*",
    "symfony/twig-bridge": "2.6.*"
  }
}
```

```php
<?php
use Symfony\Bridge\Twig\Extension\TranslationExtension;
use Symfony\Component\Translation\Loader\MoFileLoader;
use Symfony\Component\Translation\MessageSelector;
use Symfony\Component\Translation\Translator;

require_once 'vendor/autoload.php';

$domain = 'messages';
$locale = 'de_DE';

$translator = new Translator( $locale, new MessageSelector(), __DIR__ . '/cache/translator' );
$translator->addLoader( $domain, new MoFileLoader());
$translator->addResource( $domain, __DIR__ . '/locales/' . $locale . '/LC_MESSAGES/' . $domain . '.mo', $locale );

$twig = new Twig_Environment(new Twig_Loader_Filesystem('templates'), ['cache' => __DIR__ . '/cache/twig', 'debug' => false]); // twig templates should be cached, poEdit will be able to extract strings from cache files
// $twig->addExtension(new Twig_Extension_Debug());
$twig->addExtension(new TranslationExtension($translator));

echo $twig->render('index.twig') . PHP_EOL;
```

## Twig with native gettext

```json
{
  "require": {
    "twig/twig": "1.16.*",
    "twig/extensions": "1.2.*"
  }
}
```

```php
<?php
require_once 'vendor/autoload.php';

$locale     = 'de_DE';
$domain = 'messages';

putenv('LANGUAGE=' . $locale);
setlocale(LC_ALL, $locale . '.utf8');
bindtextdomain($domain, __DIR__ . '/locales'); // gettext will look for .mo files at: `./locales/$locale/LC_MESSAGES/$domain.mo`
//bind_textdomain_codeset($domain, 'UTF-8'); // optional if your encoding is utf
//textdomain($domain); // optional if `$domain == 'messages'`

$twig = new Twig_Environment(new Twig_Loader_Filesystem('templates'), ['cache' => __DIR__ . '/cache/twig', 'debug' => false]);
//$twig->addExtension(new Twig_Extension_Debug());
$twig->addExtension(new Twig_Extensions_Extension_I18n());
//$twig->addExtension(new Twig_Extensions_Extension_Intl());


echo $twig->render('index.twig');
```

I enabled the Twig cache so Poedit could extract gettext calls from compiled PHP templates. Render the templates before scanning and refresh the cache when strings change. These are the original 2014 Twig and Symfony APIs.
