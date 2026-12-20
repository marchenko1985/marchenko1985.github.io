# Supply the legacy Actions Runner Controller webhook certificate manually

The 2022 controller chart supported `RunnerDeployment` without cert-manager. The Kubernetes API server still had to verify the admission webhook. Disabling certificate automation made renewal our responsibility.

1. In `actions-runner-system` create a TLS Secret named `actions-runner-controller-serving-cert` using a freshly issued server certificate and its matching private key. Keep private material outside Git.
2. Include `actions-runner-controller-webhook.actions-runner-system.svc` and its `.cluster.local` form in the DNS subject alternative names. Check that the service and namespace actually match the release.
3. Give the chart the **public CA bundle** in base64 and supply runner authentication through a separate secret.

```yaml
certManagerEnabled: false
admissionWebHooks:
  caBundle: REPLACE_WITH_BASE64_CA_PEM
```

Inspect the rendered webhook configuration, service endpoints and controller events before diagnosing slow registration. A CA mismatch prevents admission before a runner can contact GitHub. Rotate the certificate and CA trust together when needed.

These are [legacy chart settings](https://github.com/actions-runner-controller/actions-runner-controller/blob/master/docs/detailed-docs.md#using-without-cert-manager). Current runner scale sets have a different installation model. Restrict self-hosted jobs to trusted workflows and isolate them from production workloads.
