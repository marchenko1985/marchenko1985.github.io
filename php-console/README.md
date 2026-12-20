# Run PHP code only when the file is the CLI entry point

I wanted the PHP equivalent of Python’s `if __name__ == "__main__"`. Including the file should define `test()` without invoking it. The original `!debug_backtrace()` check relied on the call stack. Compare the actual script path instead.

```php
<?php
function test() {
    echo 'hello world', PHP_EOL;
}

if (PHP_SAPI === 'cli' && realpath($_SERVER['SCRIPT_FILENAME'] ?? '') === __FILE__) {
    test();
}
```

Save it as `test.php` and run `php test.php` to print the greeting. Running `php -r 'require "test.php";'` should print nothing. [Original discussion](https://stackoverflow.com/questions/2413991/php-equivalent-of-pythons-name-main).
