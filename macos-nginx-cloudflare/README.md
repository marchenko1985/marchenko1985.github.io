# Diagnose a Cloudflare 502 from Nginx on macOS

After a macOS upgrade, services on the Mac still worked but every upstream on the LAN failed. Cloudflare returned 502. Nginx logged `connect() failed (65: No route to host)`, yet curl worked from an SSH shell on the same machine.

The missing permission was under **System Settings → Privacy & Security → Local Network**. Nginx was disabled there. Testing from the shell proved that the host had a route. It did not test the permission of the Nginx process.

## Reconstruct the proxy path

I had switched from [Traefik](../../03/macos-traefik-cloudflare/README.md) after intermittent failures. Homebrew Nginx listened on port 8080. I forwarded external TCP 443 to that port and configured **TLS** on the listener. The forwarded connection still carried HTTPS.

```nginx
server {
    listen 8080 ssl;
    server_name grafana.example.org;
    ssl_certificate /opt/homebrew/etc/nginx/cloudflare.pem;
    ssl_certificate_key /opt/homebrew/etc/nginx/cloudflare.key;
    ssl_client_certificate /opt/homebrew/etc/nginx/authenticated_origin_pull_ca.pem;
    ssl_verify_client on;
    location / {
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_pass http://127.0.0.1:3000;
    }
}
```

Full (strict) lets Cloudflare validate the origin certificate. Authenticated Origin Pulls lets Nginx verify the connecting client. Neither replaces end-user authentication. Restrict the origin firewall and keep Grafana and Prometheus protected. Grafana Live also needs WebSocket upgrade handling.

I factored repeated TLS and forwarding settings into `cloudflare.conf` and `proxy_headers.conf`. Use an explicit default server to reject unknown hosts. Otherwise the first configured site may answer for an unrelated name. Run `nginx -t` before `nginx -s reload`. On this machine the error log was `/opt/homebrew/var/log/nginx/error.log`. For basic counters I used [stub_status](https://nginx.org/en/docs/http/ngx_http_stub_status_module.html) and inspected logs for individual upstream failures.
