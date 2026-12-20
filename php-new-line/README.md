# Platform-specific line endings in PHP

The `PHP_EOL` constant gives the line ending for the platform running PHP.

```php
echo "first", PHP_EOL, "second", PHP_EOL;
```


For a file or protocol with a prescribed line ending, use `"\n"` for LF or `"\r\n"` for CRLF explicitly. A PHP script running on Linux still uses LF when a Windows browser requests it.
