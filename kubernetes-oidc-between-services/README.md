# Authenticate service calls with projected Kubernetes service account tokens

On AKS the mounted default token was a JWT with a discoverable issuer. Its audience was intended for Kubernetes. I wanted a token that a specific internal API could accept without sharing a static credential between services.

Use a dedicated ServiceAccount and project a token into the calling pod. The fragment belongs under the pod spec. Mount `identity` read-only in the application container.

```yaml
serviceAccountName: report-reader
automountServiceAccountToken: false
volumes:
  - name: identity
    projected:
      sources:
        - serviceAccountToken:
            path: token
            audience: reports-api
            expirationSeconds: 600
```

The subject has the form `system:serviceaccount:dev:report-reader`. Validate the signature against the configured issuer’s keys, issuer, audience and expiry. Then authorize the exact namespace and service account for this operation. If prompt revocation of a deleted bound object matters, evaluate Kubernetes TokenReview with the appropriate audience.

## Token renewal in .NET

The [client example](dotclient/Program.cs) separates reading the projected file from requesting a token through the Kubernetes API. Kubelet replaces the file before expiration. Reopen it when acquiring credentials and avoid pinning the original bytes for the lifetime of an HttpClient.

During local development I tried the `serviceaccounts/token` subresource with the local kubeconfig. That requires explicit permission to request that identity. Restrict it to the intended account. In my tests the default mount, projected token and API request had different lifetimes. Inspect the issued expiry. For local kind clusters also check that the verifier can access the configured issuer and JWKS.

[Project settings](dependencies.txt) · [Kubernetes service account documentation](https://kubernetes.io/docs/concepts/security/service-accounts/)
