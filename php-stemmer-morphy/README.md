# Find Russian and English base forms with phpMorphy

I needed dictionary normalization on shared PHP hosting. [phpMorphy](https://phpmorphy.sourceforge.net/) 0.3.7 worked without a separate search server. The code still needs the dictionary files and PHP’s multibyte string extension.

My wrapper uppercases input, chooses a dictionary and returns the first base form in lowercase. `Киеве` became `киев` and `Cities` became `city`. Unknown words return `null`. Ambiguous inputs can have several valid forms.

## Historical Composer configuration

The Russian archive was UTF-8 and the English one Windows-1250. The English test only exercised ASCII. Check the encodings before extending this to other languages.

```json
{
  "repositories": [
    {
      "type": "package",
      "package": {
        "name": "phpmorphy/ru",
        "version": "0.3.7",
        "dist": {
          "url": "http://sourceforge.net/projects/phpmorphy/files/phpmorphy-dictionaries/0.3.x/ru_RU/morphy-0.3.x-ru_RU-nojo-utf8.zip/download",
          "type": "zip"
        }
      }
    },
    {
      "type": "package",
      "package": {
        "name": "phpmorphy/en",
        "version": "0.3.7",
        "dist": {
          "url": "http://sourceforge.net/projects/phpmorphy/files/phpmorphy-dictionaries/0.3.x/en_EN/morphy-0.3.x-en_EN-windows-1250.zip/download",
          "type": "zip"
        }
      }
    },
    {
      "type": "package",
      "package": {
        "name": "phpmorphy/phpmorphy",
        "version": "0.3.7",
        "dist": {
          "url": "http://sourceforge.net/projects/phpmorphy/files/phpmorphy/0.3.7/phpmorphy-0.3.7.zip/download",
          "type": "zip"
        },
        "require": {
          "phpmorphy/ru": "x",
          "phpmorphy/en": "x"
        },
        "autoload": {
          "files": ["src/common.php"]
        }
      }
    }
  ],
  "require": {
    "phpmorphy/phpmorphy": "0.3.x"
  }
}
```

## play.php

```php
<?php
require_once 'vendor/autoload.php';

class Morphy
{
    /**
        * @var phpMorphy
        */
    private $enMorphy;

    /**
        * @var phpMorphy
        */
    private $ruMorphy;

    public function __construct($storage = PHPMORPHY_STORAGE_FILE)
    {
        $this->ruMorphy = new phpMorphy(
            new phpMorphy_FilesBundle(realpath(PHPMORPHY_DIR . '/../../ru/'), 'rus'),
            array('storage' => $storage));

        $this->enMorphy = new phpMorphy(
            new phpMorphy_FilesBundle(realpath(PHPMORPHY_DIR . '/../../en/'), 'eng'),
            array('storage' => $storage)
        );
    }

    /**
        * @param string $word to get base from
        * @return string
        */
    public function base($word)
    {
        $sanitizedWord = $this->sanitize($word);
        $result = $this->getMorphy($sanitizedWord)->getBaseForm($sanitizedWord);

        return $result ? mb_strtolower(array_shift($result), 'UTF-8') : null;
    }

    /**
        * @param string $word to sanitize
        * @return string
        */
    private function sanitize($word)
    {
        return mb_strtoupper(trim($word), 'UTF-8');
    }

    /**
        * @param string $word
        * @return phpMorphy
        */
    private function getMorphy($word)
    {
        return $this->isRussian($word) ? $this->ruMorphy : $this->enMorphy;
    }

    /**
        * @param string $word to check
        * @return bool
        */
    private function isRussian($word)
    {
        return preg_match('/[А-ЯЁ]/u', $word) ? true : false;
    }
}


$morphy = new Morphy();
echo $morphy->base('Киеве'); // киев
echo $morphy->base('Cities'); // city
```

I added `Ё` to the routing test. It lies outside `А-Я`. The original Russian archive is the `nojo` variant, so check how its entries normalize that letter. Compare [Python morphology](../../../2013/01/pymorphy/README.md).
