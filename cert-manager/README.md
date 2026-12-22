# Troubleshoot cert-manager webhook trust and Cloudflare DNS-01 issuance

Immediately after installing cert-manager v1.10.0, the first ClusterIssuer failed with `failed calling webhook "webhook.cert-manager.io"` and `x509: certificate signed by unknown authority`. At that point the API server could not yet verify the admission webhook. I checked readiness before debugging Cloudflare.

```bash
kubectl -n cert-manager get pods
cmctl check api --wait=2m
kubectl get clusterissuer letsencrypt
```

Wait for the webhook and CA injection to complete. A persistent trust error warrants checking the webhook CA bundle, service and cainjector logs. Follow the [current installation guide](https://cert-manager.io/docs/installation/) for new clusters.

## Request a wildcard certificate

For a ClusterIssuer, place the [scoped Cloudflare token](https://cert-manager.io/docs/configuration/acme/dns01/cloudflare/) in the cluster resource namespace, normally `cert-manager`. The solver references `cloudflare.apiTokenSecretRef.name` and `key`. Keep that token separate from the ACME account key. Test with the staging issuer before production.

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: wildcard-tls
  namespace: dev
spec:
  secretName: wildcard-tls
  issuerRef:
    kind: ClusterIssuer
    name: letsencrypt
  dnsNames:
    - dev.example.org
    - "*.dev.example.org"
```

Replace the example domain. The wildcard excludes the base name, so I requested both. Let cert-manager create the TLS Secret. Ingresses in `dev` can reference it by name in `spec.tls`. For separate per-service certificates, use the issuer annotation and distinct secret names.

```bash
cmctl status certificate wildcard-tls -n dev
kubectl -n dev get certificate,certificaterequest,order,challenge
```

A pending DNS-01 challenge is a later stage. Check zone permissions and TXT propagation before requesting a renewal. `cmctl renew wildcard-tls -n dev` triggers a new issuance when needed. [Troubleshooting guide](https://cert-manager.io/docs/troubleshooting/)

## Check both hostnames during a domain migration

In April 2023 I wanted the old and new domains to work side by side. One script copied the HTTP routes from the first Ingress rule, derived a new hostname from the first TLS entry and added a second Secret reference. It skipped Ingresses that already had at least two rules and two TLS entries.

That shortcut works until an Ingress serves more than one application. The first rule and the first TLS entry can belong to different hosts. Two rules could also mean that the new hostname already works for HTTP while TLS still points to the wrong Secret.

For an explicit pair of hostnames, I would now inspect the actual matches. Save the Ingress with `kubectl -n dev get ingress shop -o json > ingress.json` and run this read-only PowerShell check.

```powershell
$spec = (Get-Content ingress.json -Raw | ConvertFrom-Json).spec
$expected = @{
    'shop.dev.example.org' = 'wildcard-tls'
    'shop.dev.example.net' = 'new-wildcard-tls'
}
foreach ($name in $expected.Keys) {
    $rules = @($spec.rules | Where-Object { $_.host -eq $name })
    $tls = @($spec.tls | Where-Object { $_.hosts -contains $name })
    [pscustomobject]@{
        Hostname = $name
        Rules = $rules.Count
        Secrets = $tls.secretName -join ', '
        Matches = ($rules.Count -eq 1 -and $tls.Count -eq 1 -and
                   $tls[0].secretName -ceq $expected[$name])
    }
}
```

This checks the one-rule-per-host convention used here. A single TLS entry can cover several hosts. For wildcard rules or a controller's default certificate, check the controller's matching behavior separately.

Compare the two rules' paths, path types and backends before switching DNS. Update the deployment template too, or the next release can undo a live patch. To test the new hostname against the ingress IP before changing public DNS, use a known application endpoint.

```bash
curl --resolve shop.dev.example.net:443:192.0.2.10 https://shop.dev.example.net/health
```

Substitute the actual ingress address. The hostname in the URL drives both TLS server name indication and HTTP routing. Setting only a Host header on an HTTPS request to the IP would test the wrong certificate. Check the response body as well as the status code so a default backend can't pass for the application.
