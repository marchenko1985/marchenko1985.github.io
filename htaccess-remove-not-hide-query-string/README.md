# Redirect the home page to a clean URL while preserving Drupal’s q parameter

I wanted `/?a=b` and `/index.php?a=b` to redirect to `/`. Drupal also rewrote `/home` internally to `/index.php?q=/home`. Removing that parameter would lose the route.

This Apache 2.4 version uses `QSD` to discard the query string. Put it above the front-controller rules in the document-root `.htaccess` file.

```apache
RewriteEngine On
RewriteCond %{QUERY_STRING} .
RewriteCond %{QUERY_STRING} !(^|&)q= [NC]
RewriteRule ^(index\.php)?$ / [R=302,L,QSD,NC]
```

The nonempty check prevents a loop. The second condition matches a parameter name, so `?faq=1` still redirects while `?a=b&q=home` stays intact. For WordPress, protect its routing parameters such as `p` instead. Check other legitimate query parameters before turning the temporary redirect into a permanent one.
