# Run Traefik on macOS behind Cloudflare with authenticated origin pulls

I ran Traefik 3.3.4 directly on the Mac. The router forwarded HTTPS to Traefik and host rules selected the local service. No containers were involved. The standard Cloudflare HTTP proxy did not expose arbitrary TCP services such as PostgreSQL.

## Separate the trust decisions

- Cloudflare connects to the origin over HTTPS. I used Traefik’s ACME DNS-01 resolver with the Cloudflare provider. Limit DNS edit and zone read access to the relevant zone, protect resolver storage and use Full (strict).
- Traefik should verify the client certificate Cloudflare presents. Enable Authenticated Origin Pulls on Cloudflare and configure the corresponding CA in Traefik.
- The original `forwardedHeaders.trustedIPs` list controlled who could supply forwarding headers. It did **not** block direct connections. Restrict origin ingress separately and keep both IPv4 and IPv6 ranges current. The shared Cloudflare certificate establishes a Cloudflare origin pull. Use a custom certificate if you need tighter isolation.

This fragment belongs in the dynamic configuration. The default TLS option applies when a router has no explicit alternative.

```yaml
tls:
  options:
    default:
      clientAuth:
        caFiles:
          - /Users/example/.config/traefik/authenticated_origin_pull_ca.pem
        clientAuthType: RequireAndVerifyClientCert
```

The static file defined entry points, the resolver and a file provider. The dynamic file defined services, routers and authentication middleware. I used my own [LaunchAgent](../macos-launchd/README.md) because Homebrew could regenerate its own plist. Point it at the intended static file and supply credentials securely. Verify a proxied request succeeds and a direct request without an authorized client certificate fails.

This setup later stopped working after a few hours on my machine. I did not isolate the cause. I tried [Nginx next](../../04/macos-nginx-cloudflare/README.md).
