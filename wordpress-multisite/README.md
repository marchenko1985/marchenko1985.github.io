# Map independent domains to a WordPress Multisite network

I wanted separate sites with their own settings and users on a single WordPress installation. Sharing core files and a database simplified upgrades and backups. A network account can belong to several sites with different roles. Back up both the database and uploads.

## Route every hostname to the same installation

In my 2011 BIND setup the network used subdomains. These example records point the base name and new sites to the same server.

```text
example.test.    IN A 192.0.2.10
*.example.test.  IN A 192.0.2.10
```

Give each independent domain its own DNS record too. I configured Apache aliases for those names and the wildcard under one virtual host with rewriting enabled and `/var/www` as its document root. For HTTPS the certificates must also cover every hostname. A wildcard for the network cannot cover unrelated domains.

## Create the network

Add this line to `wp-config.php` before WordPress loads its settings.

```php
define('WP_ALLOW_MULTISITE', true);
```

Choose **Tools → Network Setup**, select subdomains, then copy the generated settings and rewrite rules into `wp-config.php` and `.htaccess`. This version also asked for `wp-content/blogs.dir`.

![Network installation, step 1](114.png)

![Network installation, step 2](26.png)

![Network installation, step 3](32.png)

Sign in again and open `/wp-admin/network/`. Create the site with a short name such as `test1` and verify that `test1.example.test` works before mapping its domain.

![Network administration, step 4](6.png)

![Network administration, step 5](41.png)

![Network administration, step 6](71.png)

## Map the public name

WordPress has supported [native domain mapping](https://developer.wordpress.org/advanced-administration/multisite/domain-mapping/) since 4.5. The remaining steps explain the older installation.

I installed [WordPress MU Domain Mapping](https://wordpress.org/plugins/wordpress-mu-domain-mapping/) under `wp-content/plugins`, copied `sunrise.php` to `wp-content` and added this setting before the call to load `wp-settings.php`.

```php
define('SUNRISE', 'on');
```

Network-activate the plugin and set the server IP in network settings. Under the individual site’s **Tools** menu add the alias and mark it primary. Check the public URL and the login redirect separately. The network and the mapped domain cannot share a browser cookie across unrelated names.

![Legacy domain mapping, step 7](8.png)

![Legacy domain mapping, step 8](9.png)

![Legacy domain mapping, step 9](10.png)

References from the setup include [Create a Network](https://codex.wordpress.org/Create_A_Network) and [running WordPress 3.0 sites on separate domains](http://www.binaryturf.com/run-multiple-sites-wordpress-30-separate-domains/).
