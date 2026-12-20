# Configure a CA bundle for PHP cURL and Guzzle on Windows

My Azure requests failed certificate verification because the client needed a trusted CA bundle. I used the [curl CA extract](https://curl.se/docs/caextract.html). Store the PEM file outside the web root and keep it updated.

```php
$bundle = 'C:/certs/cacert.pem';
curl_setopt($ch, CURLOPT_CAINFO, $bundle);
```

For Guzzle the equivalent client option is `verify`.

```php
$client = new \GuzzleHttp\Client(['verify' => 'C:/certs/cacert.pem']);
```

Check that the PHP worker can read the file. If the chain is trusted but the hostname does not match, changing the CA file will not solve the problem. Leave peer and hostname verification enabled.
