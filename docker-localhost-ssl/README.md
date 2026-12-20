# Trust a local HTTPS reverse proxy from both macOS and Docker

A browser and a container have different trust stores and different views of loopback. I used [mkcert](https://github.com/FiloSottile/mkcert) on macOS and `whoami.vcap.me` and `nginx.vcap.me` as test names. Verify that the names resolve to loopback on the host.

```bash
brew install mkcert
mkcert -install
mkdir -p certs
mkcert -cert-file certs/vcap.me.crt -key-file certs/vcap.me.key "*.vcap.me"
cp "$(mkcert -CAROOT)/rootCA.pem" certs/ca.crt
```

In my Compose setup `jwilder/nginx-proxy` mounted `./certs` at `/etc/nginx/certs`. Set each upstream’s `VIRTUAL_HOST` to its test name and select the wildcard pair with `CERT_NAME=vcap.me`. Keep keys out of Git.

Inside another container, the same names must resolve to the proxy on the shared network. I used `extra_hosts` with a fixed proxy address. Network aliases on the proxy avoid pinning that address. Mount only the public CA certificate in clients and use `curl --cacert /path/to/ca.crt https://whoami.vcap.me/` or update the client trust store. Copying the file alone may have no effect.

My alternative was a preconfigured `tarampampam/localhost` proxy with `*.localhost.tools` and Traefik labels. That depended on an externally maintained domain and shared certificate. For a local CA keep `rootCA-key.pem` private to the issuing machine.
