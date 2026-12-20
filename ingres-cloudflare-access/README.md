# Protect a Kubernetes Ingress with Cloudflare Access and origin TLS

I wanted to put an internal dashboard behind an identity provider. I tested with nginx first so that a certificate, routing or sign-in error could be traced to one layer.

```mermaid
sequenceDiagram
    participant B as Browser
    participant C as Cloudflare Access
    participant I as Identity provider
    participant O as Origin ingress
    B->>C: Request protected hostname
    C->>I: Authenticate visitor
    I-->>C: Identity
    C->>C: Evaluate access policy
    C->>O: Forward allowed request over verified TLS
```

## Route through the edge

![Proxied DNS record](proxied.png)

The proxied DNS record sent the browser to Cloudflare. It did not close the path to the origin. Restrict origin reachability, for example with a tunnel or a firewall using the [published Cloudflare networks](https://www.cloudflare.com/ips/). A source range alone identifies shared infrastructure. Validate the Access assertion and application audience at the origin or use an integration that does so.

## Diagnose the certificate

The controller logged `local SSL certificate cf/selfsigned-key was not found. Using default certificate`. I had flattened the PEM content and then used the wrong Secret type. Preserve the header, footer and line breaks. Create the TLS Secret in the Ingress namespace and reference the exact name in `spec.tls`.

```bash
kubectl -n cf create secret tls origin-tls --cert=origin.crt --key=origin.key
kubectl -n cf get secret origin-tls -o jsonpath='{.type}'
kubectl -n ingress logs -l name=nginx-ingress-microk8s
```

The expected type is `kubernetes.io/tls`. The last command used the labels from my MicroK8s installation. Check hostname coverage as well. Flexible left the origin leg unencrypted. Full worked with a self-signed certificate. I chose **Full (strict)** and a Cloudflare Origin CA certificate. A public issuer through cert-manager was the other option. See [the nginx TLS experiment](../cloudflare-ssl-ttls-modes/README.md).

![Origin CA certificate options](origin.png)

## Apply the identity policy

I added a self-hosted application for the hostname and selected a provider and an allow policy. Test a permitted account, an account outside the policy and a direct origin request. Only the permitted path should reach the backend. Keep the dashboard’s own authorization in place.

![Cloudflare Access application configuration](applications.png)

![Protected applications in the launcher](applauncher.png)
