# Supply the Actions Runner Controller webhook certificate on Deckhouse

On our Deckhouse cluster the cert-manager integration differed from the one assumed by [actions-runner-controller 0.20.2](https://github.com/actions/actions-runner-controller/releases/tag/v0.20.2). The API server had to trust the admission webhook before it could create runner resources.

I split the release manifest into namespace, controller resources and webhook configurations. The three values that had to agree were the Service DNS name, the certificate mounted by the controller and the CA bundle in each webhook.

1. Create `actions-runner-system`. Check the service name in `clientConfig.service`.
2. I used [CFSSL](https://github.com/cloudflare/cfssl/releases) to issue a server certificate with `webhook-service.actions-runner-system.svc` among its DNS names. Keep the signing key private.
3. Create `webhook-server-cert` in the same namespace with the server certificate and key. Apply the CRDs, RBAC, Service and controller resources. Wait for ready endpoints.
4. For each validating and mutating webhook, set `clientConfig.caBundle` to the base64-encoded **CA certificate**. Replace the automatic injection configuration if managing the bundle manually.

```bash
kubectl -n actions-runner-system create secret tls webhook-server-cert   --cert=webhook-service.pem --key=webhook-service-key.pem
openssl base64 -A -in ca.pem
```

Before creating a runner, check the webhook service endpoints and the manager logs. The original runner pod was named `prom1-runner`.

```bash
kubectl -n actions-runner-system get endpoints webhook-service
kubectl -n actions-runner-system logs deployment/controller-manager -c manager
kubectl -n actions-runner-system logs prom1-runner -c runner
```

Manual issuance also means tracking expiry and rotating the mounted certificate and trust bundle. These resource names belong to the old controller release.
