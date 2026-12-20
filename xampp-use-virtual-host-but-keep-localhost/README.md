# Keep localhost when adding an Apache virtual host in XAMPP

I wanted `http://localhost:85/` to keep serving `htdocs` and `http://dumper.test:85/` to serve the project subdirectory. Apache uses the first matching virtual host for unknown hostnames, so list localhost first.

Map `127.0.0.1 dumper.test` in the Windows hosts file and enable the include for `C:\xampp\apache\conf\extra\httpd-vhosts.conf`. Add the loopback listener only if the port isn’t already covered by a `Listen` directive. This revision uses Apache 2.4 syntax. The old example used `NameVirtualHost` and Apache 2.2 access rules.

```apache
Listen 127.0.0.1:85

<VirtualHost 127.0.0.1:85>
    ServerName localhost
    DocumentRoot "C:/xampp/htdocs/"
</VirtualHost>

<VirtualHost 127.0.0.1:85>
    ServerName dumper.test
    DocumentRoot "C:/xampp/htdocs/dumper"
    <Directory "C:/xampp/htdocs/dumper">
        Require local
    </Directory>
</VirtualHost>
```

Run `httpd.exe -t` to check syntax and `httpd.exe -S` to inspect virtual host selection before restarting Apache.
