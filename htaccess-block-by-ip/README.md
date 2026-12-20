# Redirect selected IP addresses once with Apache mod_rewrite

The original `.htaccess` rule redirected clients to a special page. It didn’t block access. Its pattern also matched longer IP addresses and could redirect the destination back to itself.

In a document-root `.htaccess` file, exclude the destination and anchor both ends of the address match. These are example addresses. Use a temporary redirect while testing.

```apache
RewriteEngine On
RewriteCond %{REMOTE_ADDR} ^(192\.0\.2\.8|198\.51\.100\.24)$
RewriteRule !^special\.page\.html$ /special.page.html [R=302,L]
```

Behind a reverse proxy, check which address Apache actually sees. For access control, use Apache authorization directives instead of a redirect.
