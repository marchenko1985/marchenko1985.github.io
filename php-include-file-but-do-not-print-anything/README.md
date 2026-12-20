# Capture a PHP include’s output as a string

`include` returns a value separately from what the file prints. Start a buffer, include the trusted template and read the buffer before discarding it. The `finally` block also runs if the template throws.

```php
function get_include_contents($filename) {
    if (!is_file($filename)) return false;
    ob_start();
    try {
        include $filename;
        return ob_get_contents();
    } finally {
        ob_end_clean();
    }
}

$html = get_include_contents(__DIR__ . '/somefile.php');
```

A missing file returns `false`. An empty template returns an empty string. The included code runs in the function’s scope and must leave the buffer stack intact.
