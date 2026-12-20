# Keep nginx behind a Cloudflare Tunnel on macOS

When my ISP stopped providing a public IP, wildcard DNS and port forwarding to the Mac mini stopped working. Cloudflared could reach HTTP services directly, but my PHP sites still needed nginx to pass requests to PHP-FPM.

I installed `cloudflared` with Homebrew and used the service installation command from the Cloudflare dashboard. Keep the tunnel token private. The [macOS service](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/do-more-with-tunnels/local-management/as-a-service/macos/) installed with `sudo` runs under launchd at `/Library/LaunchDaemons/com.cloudflare.cloudflared.plist`. Checking `brew services list` alone led me to the wrong service.

Route the public hostname to `http://127.0.0.1:8080` and preserve the host header. Here is the Prometheus proxy adapted to loopback. Protect the hostname with an access policy before exposing a dashboard.

```nginx
server {
    listen 127.0.0.1:8080;
    server_name prometheus.example.org;
    location / {
        proxy_set_header Host $host;
        proxy_pass http://127.0.0.1:9090;
    }
}
```

Check `curl -H 'Host: prometheus.example.org' http://127.0.0.1:8080/` before debugging the tunnel. Only the local hop uses plain HTTP. No inbound router rule is needed.
