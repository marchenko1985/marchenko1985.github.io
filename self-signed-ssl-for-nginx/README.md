# Serve localhost over HTTPS with nginx and a self-signed certificate

My original commands wrote the files in one directory and pointed nginx at another. Use the same absolute paths throughout. The following local test uses OpenSSL 1.1.1 or newer and includes the hostname in the subject alternative name.

```bash
umask 077
openssl req -x509 -newkey rsa:2048 -nodes -days 30 \
  -subj '/CN=localhost' -addext 'subjectAltName=DNS:localhost' \
  -keyout /srv/ssl/nginx.key -out /srv/ssl/nginx.pem
```

Use an existing private directory and a fresh pair of filenames. The key is unencrypted and must remain readable only by the account that loads it.

```nginx
server {
    listen 127.0.0.1:443 ssl;
    server_name localhost;
    ssl_certificate /srv/ssl/nginx.pem;
    ssl_certificate_key /srv/ssl/nginx.key;
    root /var/www;
}
```

Run `nginx -t` before reloading. Test with `curl --cacert /srv/ssl/nginx.pem https://localhost/`. Passing the certificate to curl limits trust to this invocation. A browser will still warn unless it trusts the issuer. [nginx TLS module](https://nginx.org/en/docs/http/ngx_http_ssl_module.html).
