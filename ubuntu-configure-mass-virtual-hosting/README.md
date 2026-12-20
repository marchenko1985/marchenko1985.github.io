# Map local subdomains to Apache document roots with mod_vhost_alias

After [wildcard DNS](../ubuntu-configure-dns-for-development-enviroment/README.md) resolves a hostname to this machine, Apache can select the project directory from the host header. I used two layouts, one for plain sites and one for Zend projects with a `public` directory.

Enable the module with `sudo a2enmod vhost_alias`. This Apache 2.4 version of the original setup uses `/etc/apache2/sites-available/mass.conf` and keeps the projects local.

```apache
<Directory "/srv/sites">
    Require local
</Directory>

<VirtualHost *:80>
    ServerName simple.dev.test
    ServerAlias *.simple.dev.test
    UseCanonicalName Off
    VirtualDocumentRoot /srv/sites/simple/%0
</VirtualHost>

<VirtualHost *:80>
    ServerName zf.dev.test
    ServerAlias *.zf.dev.test
    UseCanonicalName Off
    VirtualDocumentRoot /srv/sites/zf/%0/public
</VirtualHost>
```

`%0` expands to the entire hostname. These are the two index paths I would create for the same project name.

| Host | File |
| --- | --- |
| `test1.simple.dev.test` | `/srv/sites/simple/test1.simple.dev.test/index.php` |
| `test1.zf.dev.test` | `/srv/sites/zf/test1.zf.dev.test/public/index.php` |

```bash
sudo a2ensite mass.conf
sudo apache2ctl configtest && sudo systemctl reload apache2
curl --resolve test1.simple.dev.test:80:127.0.0.1 http://test1.simple.dev.test/
```

The curl command tests Apache without relying on DNS. To name the directory simply `test1`, use `%1` as in my [combined development setup](../ubuntu-devenv/README.md).
