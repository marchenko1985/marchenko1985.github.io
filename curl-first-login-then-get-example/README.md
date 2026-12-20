# Keeping a PHP cURL session between a login POST and a GET

Reuse the handle and enable its cookie engine before the first request. The original example set `CURLOPT_POSTFIELDS`, then changed only the URL. That can send the original login fields to the second URL. Switch back to GET explicitly.

This example assumes a test service that accepts form credentials, returns a session cookie and exposes a protected notes page on the same host.

```php
<?php
$ch = curl_init('https://example.com/login');
curl_setopt_array($ch, [
    CURLOPT_COOKIEFILE => '',
    CURLOPT_RETURNTRANSFER => true,
    CURLOPT_TIMEOUT => 30,
    CURLOPT_POSTFIELDS => http_build_query([
        'login' => $login,
        'pass' => $password,
    ]),
]);
if (curl_exec($ch) === false || curl_getinfo($ch, CURLINFO_HTTP_CODE) >= 400) {
    throw new RuntimeException('Login request failed');
}

curl_setopt($ch, CURLOPT_HTTPGET, true);
curl_setopt($ch, CURLOPT_URL, 'https://example.com/notes');
$content = curl_exec($ch);
if ($content === false || curl_getinfo($ch, CURLINFO_HTTP_CODE) !== 200) {
    throw new RuntimeException('Could not fetch notes');
}
curl_close($ch);
```

The empty cookie filename enables in-memory cookies. No shared cookie file is required. Keep TLS verification enabled. Check the application's success marker too, since a failed login can return a 200 response containing the login form.
