# Route a multilingual WordPress 3.3.1 network through nginx and PHP-FPM

I wanted one Multisite subdomain per language. All sites shared `/var/www` and a single PHP-FPM pool. The wildcard handled subdomains. I added the bare network hostname explicitly below.

The original Debian installation used nginx, MySQL, PHP 5 FPM, GD, MySQL support and APC. This is the historical server block from `/etc/nginx/sites-available/example.com`. The `ms-files.php` and `ms-filemap` rules were specific to legacy media handling.

```nginx
server {
    server_name example.com *.example.com;
    index  index.php index.html index.htm;
    charset utf-8;
    root /var/www;

    location / {
        try_files $uri $uri/ /index.php?$args;
    }

    rewrite /wp-admin$ $scheme://$host$uri/ permanent;

    location ~* \.(js|css|png|jpg|jpeg|gif|ico)$ {
        expires max;
        log_not_found off;
    }

    rewrite /files/$ /index.php last;

    set $cachetest "$document_root/wp-content/ms-filemap/${host}${uri}";
    if ($uri ~ /$) {
        set $cachetest "";
    }
    if (-f $cachetest) {
        rewrite ^ /wp-content/ms-filemap/${host}${uri} break;
    }

    if ($uri !~ wp-content/plugins) {
        rewrite /files/(.+)$ /wp-includes/ms-files.php?file=$1 last;
    }

    if (!-e $request_filename) {
        rewrite ^/[_0-9a-zA-Z-]+(/wp-.*) $1 last;
        rewrite ^/[_0-9a-zA-Z-]+.*(/wp-admin/.*\.php)$ $1 last;
        rewrite ^/[_0-9a-zA-Z-]+(/.*\.php)$ $1 last;
    }

    location ~ \.php$ {
        try_files $uri =404;
        fastcgi_split_path_info ^(.+\.php)(/.+)$;
        include fastcgi_params;
        fastcgi_index index.php;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        fastcgi_pass 127.0.0.1:9000;
    }
}
```

Check that the pool listens on `127.0.0.1:9000` or change `fastcgi_pass` to its socket. Enable the site and verify the configuration before reloading. Create the database once and grant a dedicated WordPress account access.

```bash
ln -s /etc/nginx/sites-available/example.com /etc/nginx/sites-enabled/example.com
nginx -t
mysqladmin -u root -p -v create example
```

Follow the [Multisite setup](../../../2011/07/wordpress-multisite/README.md). Give the PHP worker write access to `uploads` and the old `blogs.dir` without making them world-writable.

For Ukrainian I installed separate `uk.mo` files for core in `wp-content/languages` and Twenty Eleven in `wp-content/themes/twentyeleven/languages`. Those catalogs translated UI strings. Each site still needed its own content.

Historical references include [nginx](https://codex.wordpress.org/Nginx) and [multilingual WordPress](https://codex.wordpress.org/Multilingual_WordPress).
