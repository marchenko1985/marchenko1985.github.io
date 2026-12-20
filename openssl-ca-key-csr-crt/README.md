# Issue a local HTTPS certificate with OpenSSL and verify the hostname

The CA signs a certificate request containing the service public key. nginx needs the issued certificate and service key. The test client only needs the CA certificate. Use a fresh, private directory for this local demonstration.

```bash
umask 077
openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj '/CN=Demo CA' \
  -addext 'basicConstraints=critical,CA:TRUE' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.crt
openssl req -new -newkey rsa:2048 -nodes -subj '/CN=demo.example.org' \
  -keyout cert.key -out cert.csr
cat > cert.ext <<'EOF'
basicConstraints=critical,CA:FALSE
subjectAltName=DNS:demo.example.org
extendedKeyUsage=serverAuth
EOF
openssl x509 -req -in cert.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -days 100 -extfile cert.ext -out cert.crt
openssl verify -CAfile ca.crt -purpose sslserver -verify_hostname demo.example.org cert.crt
```

This example uses OpenSSL with `-addext` support and writes unencrypted test keys. Keep the CA key off the service host. The original interactive request relied on the common name. Modern clients check the subject alternative name in the **issued certificate**.

After configuring nginx with `ssl_certificate` and `ssl_certificate_key`, test a local listener with `curl --cacert ca.crt --resolve demo.example.org:443:127.0.0.1 https://demo.example.org/`. The URL supplies the hostname while the address override selects the server.
