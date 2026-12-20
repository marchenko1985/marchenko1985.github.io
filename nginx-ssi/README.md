# Share an HTML header and footer with Nginx server-side includes

For a few static pages I wanted to edit the navigation once. Nginx can expand includes while serving an HTML response. The directive belongs in the effective server or location block.

```nginx
server {
    listen 80;
    root /usr/share/nginx/html;
    ssi on;
    location /include/ { internal; }
}
```

In `index.html` and `about.html`, use `virtual` for URI paths beginning at the site root.

```html
<!doctype html>
<html>
<head><!--# include virtual="/include/head.html" --></head>
<body>
  <!--# include virtual="/include/header.html" -->
  <main>Page-specific text</main>
  <!--# include virtual="/include/footer.html" -->
</body>
</html>
```

Run `nginx -t` and fetch the page through Nginx. Opening the file directly leaves the includes as comments. If the response still contains the directives, check `Content-Type: text/html` and the active location. The old layout experiment selected an include from `$request_uri`. Query strings and missing files made that brittle. Use fixed includes or a whitelist of page paths instead.
