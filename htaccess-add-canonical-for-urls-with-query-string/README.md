# Send an HTTP canonical link for tracking URLs in Apache

I wanted `/article/?utm_source=mail` to point search engines to `/article/` on a static site. An HTTP `Link` header works without editing the HTML. My original rule removed all parameters and used the request’s Host header. This example fixes the public origin and limits the rule to a single tracking parameter.

```apache
SetEnvIf Request_URI "^(/.*)$" CANONICAL_PATH=$1
RewriteEngine On
RewriteCond %{QUERY_STRING} ^utm_source=[^&]+$
RewriteRule ^ - [E=TRACKING_URL:1]
Header add Link "<https://example.com%{CANONICAL_PATH}e>; rel=\"canonical\"" env=TRACKING_URL
```

This assumes an Apache site-root configuration with mod_setenvif, mod_rewrite and mod_headers. Test both the tracked and clean URLs with `curl -I`. Keep content-changing parameters such as pagination, and avoid conflicting HTML canonicals.

[Google’s canonicalization documentation](https://developers.google.com/search/docs/crawling-indexing/consolidate-duplicate-urls).
