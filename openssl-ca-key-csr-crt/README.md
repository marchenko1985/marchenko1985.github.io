# openssl ca, key, csr and crt

## CA private key

```bash
openssl genrsa -out ca.key 2048
```

This one is private and should be kept in safe

## CA certificate

```bash
# CA certificate
#   Country Name (2 letter code) []:UA
#   State or Province Name (full name) []:Kiev
#   Locality Name (eg, city) []:Kiev
#   Organization Name (eg, company) []:marchenko1985.github.io
#   Organizational Unit Name (eg, section) []:ca
#   Common Name (eg, fully qualified host name) []:marchenko1985.github.io
#   Email Address []:marchenko.alexandr@gmail.com
openssl req -x509 -new -key ca.key -out ca.crt -days 10000
```

This one should be shared and added to a trusted root certificates, so all certificates signed with private CA key created in previous step will be trusted

## Private key

```bash
openssl genrsa -out cert.key 2048
```

Private key for our service

## Certificate Signing Request (CSR)

```bash
# Certificate Signing Request
#   Country Name (2 letter code) []:UA
#   State or Province Name (full name) []:Kiev
#   Locality Name (eg, city) []:Kiev
#   Organization Name (eg, company) []:marchenko1985.github.io
#   Organizational Unit Name (eg, section) []:foo
#   Common Name (eg, fully qualified host name) []:foo.marchenko1985.github.io
#   Email Address []:marchenko.alexandr@gmail.com
openssl req -new -key cert.key -out cert.csr
```

This one is not a certificate yet and usually is sent to certification authority for signing, but in our case we are CA

## Sign certificate with CA

```bash
openssl x509 -req -in cert.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out cert.crt -days 100
```

Check whats inside

```bash
openssl x509 -in cert.crt -text
```

## Test

**default.conf**

`default.nginx`

```nginx
server {
    listen              80;
    listen              443 ssl;
    server_name         foo.marchenko.net.ua;
    ssl_certificate     cert.crt;
    ssl_certificate_key cert.key;

    location / {
        root   /usr/share/nginx/html;
        index  index.html index.htm;
    }
}
```

```bash
docker run -it --rm -p 80:80 -p 443:443 -v $PWD/cert.crt:/etc/nginx/cert.crt -v $PWD/cert.key:/etc/nginx/cert.key -v $PWD/default.conf:/etc/nginx/conf.d/default.conf nginx:alpine
```

And now we can test if everything is ok

```bash
curl -v --cacert ca.crt --resolve foo.marchenko1985.github.io:443:127.0.0.1 https://foo.marchenko1985.github.io
```

Note how we are passing CA certificate which is safe to share to curl so it will recognize certificate and wont complain that it is self signed

To make real certificates it is better to use letsencrypt or [cloudflare](/cloudflare-ssl-ttls-modes)

[The same thing but with SAN](/openssl-ca-key-csr-crt-san)
