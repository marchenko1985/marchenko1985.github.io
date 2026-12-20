# Where does gzip happen between Nginx and ASP.NET Core?

After [testing the service directly](../compress-me/README.md), I put Nginx in front of two copies of the app. One returned 2,048 plain bytes. The other enabled response compression when `ENABLE_COMPRESSION` was set.

```mermaid
flowchart TD
    User --> Cloudflare --> Nginx --> GraphQL
    GraphQL --> JavaScript --> api[REST API] --> db[SQL Server]
    GraphQL --> net[.NET] --> Python --> Elasticsearch
    net --> Redis
```

For each port, compare a request without `Accept-Encoding` with one requesting gzip. Inspect the headers as well as the body size.

```bash
for port in {8081..8086}; do
  url="http://localhost:$port/kb/2"
  echo "$url"
  curl -fsS -D - -o /dev/null -w '%{size_download}\n' "$url"
  curl -fsS -D - -o /dev/null -H 'Accept-Encoding: gzip' -w '%{size_download}\n' "$url"
done
```

| Port | Route | Result in the experiment |
| --- | --- | --- |
| 8081 | Raw app | 2,048 bytes either way |
| 8082 | Compression enabled | 48 bytes with gzip |
| 8083 | Default proxy to raw app | 2,048 bytes even with gzip requested |
| 8084 | Default proxy to compression-enabled app | 48 bytes with gzip requested |
| 8085 | Force gzip upstream | 48 bytes even without a client request for gzip before enabling gunzip |
| 8086 | Nginx gzip over raw app | 48 bytes with gzip, 2,048 without |

Two settings are easy to confuse. `gzip on` lets Nginx compress eligible responses. `proxy_set_header Accept-Encoding "gzip"` asks the upstream to compress even when the client did not. In the latter case I added the gunzip module directive to decompress for clients that cannot accept gzip.

```nginx
location / {
    proxy_set_header Accept-Encoding "gzip";
    gunzip on;
    proxy_pass http://zip:80;
}
```

The saved 8085 configuration already contains `gunzip on`, while the two 48-byte readings describe the earlier configuration. Check the module is present in your build. With ingress-nginx the corresponding controller setting for compression was `use-gzip: "true"`. Direct service calls bypass that setting. Inspect each hop separately and check `Vary: Accept-Encoding` when caches are involved.

[Original .NET project settings](dependencies.txt)
