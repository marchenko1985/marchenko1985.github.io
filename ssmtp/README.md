# How PHP selected sSMTP for outgoing mail

On this Linux setup, CLI PHP and PHP-FPM loaded different `php.ini` files. I configured the same sendmail-compatible command in `/etc/php5/cli/php.ini` and `/etc/php5/fpm/php.ini`.

```ini
sendmail_path = /usr/sbin/ssmtp -t
```

The relay was `smtp.gmail.com:587` with STARTTLS in `/etc/ssmtp/ssmtp.conf`. `/etc/ssmtp/revaliases` mapped local service users to sender addresses. Check the effective configuration for each SAPI and reload FPM after changes. PHP 5 and sSMTP are obsolete. For a new setup use a maintained mail client with supported authentication and keep credentials outside the application.
