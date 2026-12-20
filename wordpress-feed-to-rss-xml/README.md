# Redirect legacy rss.xml and atom.xml links to WordPress feeds

In the site-root `.htaccess` file, put these rules above the generated WordPress block. Specify the root path explicitly. A query-only redirect can keep the incoming feed filename and match the same rule again.

```apache
RewriteEngine On
RewriteRule ^atom\.xml$ /?feed=atom [R=302,L]
RewriteRule ^rss\.xml$ /?feed=rss2 [R=302,L]
```

Check `curl -IL https://example.com/rss.xml`. The first redirect should point to `/?feed=rss2`. WordPress may then redirect to its configured feed permalink.
