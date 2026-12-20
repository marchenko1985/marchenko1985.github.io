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
