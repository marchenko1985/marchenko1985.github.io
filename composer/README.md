# Separate PHP runtime dependencies and development tools with Composer

I used [Composer](https://getcomposer.org/download/) to load application classes from `src` and test classes from `tests`. The `autoload-dev` and `require-dev` entries can be omitted from a production install with `composer install --no-dev`.

```bash
composer search phpunit
composer init
```

The original manifest used wildcard versions and allowed development releases. It records the structure only. Swift Mailer is retired. Choose supported packages and explicit constraints before installing anything.

```json
{
  "name": "mac2000/example",
  "description": "example",
  "license": "MIT",
  "minimum-stability": "dev",
  "autoload": {
    "psr-4": { "Acme\\": "src" }
  },
  "autoload-dev": {
    "psr-4": { "Acme\\Tests\\": "tests" }
  },
  "require": {
    "swiftmailer/swiftmailer": "*"
  },
  "require-dev": {
    "phpunit/phpunit": "*"
  }
}
```

## Analysis tools

My PhpStorm 7.1 setup needed PHPUnit 3.7.x. The other tools checked code smells, PSR-2 style, duplication and dependencies. I used the global Composer directory under `%APPDATA%\Composer` and added `vendor\bin` beneath it to PATH. Use `composer global config bin-dir --absolute` to locate the actual directory.

```bash
phpmd ./ text cleancode,codesize,controversial,design,naming,unusedcode --exclude vendor

phpcs --ignore=vendor --standard=psr2 ./

phpcpd --exclude=vendor ./

pdepend --jdepend-chart=jdepend.svg --overview-pyramid=pyramid.svg --ignore=vendor ./

phpunit  --coverage-html ./report
```
