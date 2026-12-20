# Create a local PHP project by adding a directory on Ubuntu

The goal was to start another Drupal, WordPress or Zend project without editing DNS and Apache every time. My first [mass virtual hosting example](../ubuntu-configure-mass-virtual-hosting/README.md) used `%0`, the entire hostname, as a folder name. The more convenient layout used `%1`, the first component. A directory called `test1` was enough.

## How the pieces fit

1. Install the [LAMP stack](../../01/ubuntu-desktop-easiest-lamp/README.md). My Ubuntu installation used `tasksel --list-tasks` and the `lamp-server`, `dns-server` and `mail-server` tasks. I checked localhost before adding the other layers.
2. Set up [wildcard DNS](../ubuntu-configure-dns-for-development-enviroment/README.md). I originally used `local.com`, which shadows a real domain. The revised examples use `dev.test`.
3. Enable `vhost_alias` and, for applications that need rewriting, `rewrite`. Give Apache traversal and read access to the project tree and write access only to the runtime directories that need it.
4. Add a virtual host per project family. This is the WordPress variant for Apache 2.4.

```apache
<VirtualHost *:80>
    ServerName wp.dev.test
    ServerAlias *.wp.dev.test
    UseCanonicalName Off
    VirtualDocumentRoot /srv/projects/wp/%1
    <Directory "/srv/projects/wp">
        Require local
        AllowOverride FileInfo
    </Directory>
</VirtualHost>
```

`http://test1.wp.dev.test/` now maps to `/srv/projects/wp/test1/`. My other roots followed the same pattern.

| Host suffix | VirtualDocumentRoot |
| --- | --- |
| `drupal.dev.test` | `/srv/projects/drupal/%1` |
| `script.dev.test` | `/srv/projects/script/%1` |
| `zf.dev.test` | `/srv/projects/zf/%1/public` |
| `nb.dev.test` | `/srv/projects/nb/%1` |

The NetBeans directory was a symlink to the workspace. Lowercase project names avoided case mismatches. With Zend I needed the `public` suffix so the rest of the application stayed outside the document root.

## What took time to diagnose

- Some PHP code assumed `$_SERVER['DOCUMENT_ROOT']` tracked the dynamic directory. It didn’t in my setup. I tried an `auto_prepend_file` workaround based on the first hostname component. Deriving paths from `__DIR__` or a configured project root avoids trusting the request host.
- The CLI and Apache could read different PHP settings. My Apache configuration was `/etc/php5/apache2/php.ini`. I enabled development errors locally and experimented with 128 MB uploads. Allow extra room in `post_max_size` for multipart overhead. My Xdebug 2 listener used loopback port 9000. Xdebug 3 uses different options and defaults to 9003.
- For mail I used Postfix and read `/var/mail/mac` in Evolution as a local mailbox. The file appeared after the first local delivery. A successful PHP `mail()` call only meant the message was accepted for delivery. Keep test mail local.

[Original Ubuntu 10.10 development environment reference](http://www.vmirgorod.name/11/1/20/drupal-development-environment-based-ubuntu-1010)
