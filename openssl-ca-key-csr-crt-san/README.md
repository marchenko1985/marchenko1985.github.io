# Issue a local HTTPS certificate for two DNS names with OpenSSL

My [first local CA experiment](../../../2021/11/openssl-ca-key-csr-crt/README.md) relied on a common name. For two hostnames I needed DNS subject alternative names on the signed certificate. Repeating CN fields in the CSR does not provide them. Run this in a fresh private directory with OpenSSL 3.

```bash
set -eu
umask 077
openssl req -x509 -newkey rsa:2048 -nodes -days 7 -subj '/CN=Local test CA' \
  -addext 'basicConstraints=critical,CA:TRUE' -addext 'keyUsage=critical,keyCertSign,cRLSign' \
  -keyout ca.key -out ca.pem
openssl req -newkey rsa:2048 -nodes -subj '/CN=demo.test' -keyout server.key -out server.csr
cat > server.ext <<'EOF'
basicConstraints=critical,CA:FALSE
extendedKeyUsage=serverAuth
subjectAltName=DNS:demo.test,DNS:www.demo.test
EOF
openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial \
  -days 2 -extfile server.ext -out server.pem
for host in demo.test www.demo.test; do
  openssl verify -CAfile ca.pem -purpose sslserver -verify_hostname "$host" server.pem
done
```

Both checks should return `server.pem: OK`. Try an unlisted hostname as a negative control. To test Nginx configure `ssl_certificate` with `server.pem` and `ssl_certificate_key` with `server.key`. Use `curl --cacert ca.pem --resolve www.demo.test:443:127.0.0.1 https://www.demo.test/` to verify SNI and trust together. Keep the unencrypted test keys private and discard the scratch directory afterward. Never install the test CA globally.
