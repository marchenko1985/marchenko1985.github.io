# Serve cached HTML before falling back to PHP in nginx, Apache and IIS

For `/about` look for `cache/about.html`. For `/about/contacts` look for `cache/about/contacts.html`. If the cache misses, serve an existing file or directory before sending the request to `index.php`.

```text
public_html/
├── cache/
│   ├── about/
│   │   └── contacts.html
│   └── about.html
└── index.php
```

These 2012 rules assume public, identical content for every reader and a normalized path. They do not distinguish cookies, query parameters or request methods. Restrict the cache to public GET and HEAD requests before using this pattern. Keep authenticated pages and form submissions away from the cache.

## nginx

```nginx
server {
    root /var/www;
    index index.php index.html index.htm;
    server_name localhost;

    # Notice `/cache$uri.html` - this is the trick
    location / {
        try_files /cache$uri.html $uri $uri/ @rewrite;
    }

    location @rewrite {
        rewrite ^/(.*)$ /index.php?q=$1;
    }

    location ~ \.php$ {
        fastcgi_split_path_info ^(.+\.php)(/.+)$;
        fastcgi_pass unix:/var/run/php5-fpm.sock;
        fastcgi_index index.php;
        include fastcgi_params;
    }
}
```

## Apache

```apache
RewriteEngine On

# Our cache
RewriteCond %{DOCUMENT_ROOT}/cache/$1.html -f
RewriteRule ^(.*)$ /cache/$1.html [QSA,L]

# Usual case
RewriteCond %{REQUEST_FILENAME} !-f
RewriteCond %{REQUEST_FILENAME} !-d
RewriteRule ^(.*)$ /index.php?q=$1 [QSA,L]
```

## IIS

```xml
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
    <system.webServer>
        <rewrite>
            <rules>
                <rule name="Static cache" patternSyntax="Wildcard" stopProcessing="true">
                    <match url="*" />
                    <conditions>
                        <add input="{APPL_PHYSICAL_PATH}cache/{R:1}.html" matchType="IsFile" />
                    </conditions>
                    <action type="Rewrite" url="cache/{R:1}.html" />
                </rule>
                <rule name="Backend" patternSyntax="Wildcard" stopProcessing="true">
                    <match url="*" />
                    <conditions>
                        <add input="{REQUEST_FILENAME}" matchType="IsFile" negate="true" />
                        <add input="{REQUEST_FILENAME}" matchType="IsDirectory" negate="true" />
                    </conditions>
                    <action type="Rewrite" url="index.php?q={R:1}" />
                </rule>
            </rules>
        </rewrite>
    </system.webServer>
</configuration>
```

The original PHP demo captured output with `ob_start` and wrote it under a path derived directly from the query string. Instead map known pages to cache paths, write complete successful responses atomically and invalidate them when content changes. Test the uncached and cached response for the same URL.
