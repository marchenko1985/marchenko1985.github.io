# Scope an Apache alias to one XAMPP virtual host

I wanted a short URL for phpMyAdmin. An `Alias` in the main server configuration can apply across hosts. To limit the mapping to one site, put it inside that site’s `VirtualHost` block in `apache\conf\extra\httpd-vhosts.conf`.

This Apache 2.4 example assumes the [local virtual host on port 85](../../01/xampp-use-virtual-host-but-keep-localhost/README.md) already exists. Add these lines inside it and visit `http://dumper.test:85/pma2/`.

```apache
Alias "/pma2/" "C:/xampp/phpMyAdmin/"
<Directory "C:/xampp/phpMyAdmin/">
    Require local
</Directory>
```

The original global mapping was `/pma` in `apache\conf\extra\httpd-xampp.conf`. Keep the trailing slash consistent on both sides. A host-specific alias doesn’t remove any other routes already configured for phpMyAdmin.
