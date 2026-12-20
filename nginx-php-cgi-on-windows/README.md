# Run PHP FastCGI behind nginx on Windows

I used nginx on port 85 and `php-cgi.exe` on loopback port 9000. The old VC9 build choice was specific to 2011. For a current [Windows PHP build](https://windows.php.net/download/) choose the non-thread-safe variant for FastCGI.

Start PHP in one console. My original setup used [RunHiddenConsole](RunHiddenConsole.zip) to hide it. The archived executable is unnecessary.

```bat
C:\PHP\php-cgi.exe -b 127.0.0.1:9000 -c C:\PHP\php.ini
```

In another console, start [nginx](https://nginx.org/en/download.html) from its installation directory so that `html` and the include files resolve correctly.

```bat
cd /d C:\nginx
nginx.exe -t && start "" nginx.exe
```

## nginx.conf

```nginx
worker_processes  1;
events {
    worker_connections  1024;
}

http {
    include       mime.types;
    default_type  application/octet-stream;
    sendfile        on;
    keepalive_timeout  65;
    gzip  on;

    server {
        listen       127.0.0.1:85;
        server_name  localhost;
        charset utf-8;
        root   html;
        index  index.php index.html index.htm;

        location / {
            try_files $uri $uri/ /index.php?q=$uri&$args;
        }

        # wordpress example
        #location /blog {
        #   try_files $uri $uri/ /blog/index.php?q=$uri&$args;
        #}

        location ~ \.php$ {
            try_files $uri =404;
            fastcgi_pass   127.0.0.1:9000;
            fastcgi_index  index.php;
            fastcgi_param  SCRIPT_FILENAME $document_root$fastcgi_script_name;
            include        fastcgi_params;
        }

    }
}
```

Test `http://127.0.0.1:85/` with a local `index.php`. The front controller receives the requested path in `q`. For a WordPress subdirectory, adjust the fallback as in the commented example. Stop nginx with `nginx.exe -s quit` and interrupt the PHP console. The old stop script killed every process with the same name.

[Original Windows setup reference](https://eksith.wordpress.com/2008/12/08/nginx-php-on-windows/)
