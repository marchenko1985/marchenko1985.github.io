# Test a namespaced External Secrets Operator sync with Azure Key Vault

After the [CronJob experiment](../../11/azure-keyvault-kubernetes/README.md), I wanted to see the smallest reconciliation loop for one namespace. The lab needed a SecretStore describing vault access and an ExternalSecret mapping a remote key to a local Secret.

```text
SecretStore/example → Azure Key Vault
ExternalSecret/example → remote key foo
Secret/secret-to-be-created → data["secret-key-to-be-managed"]
```

The original store used a service principal and the `ClientID` and `ClientSecret` fields in `azure-secret-sp`. Prefer workload identity where supported. Keep the identity limited to the intended vault entries and restrict who can create ExternalSecrets using the store.

The [2024 mapping](example.external-secret.yml) requests an hourly refresh with creation policy Owner. Deleting the owning object can therefore remove its target. Check whether the target is already managed before applying it.

```bash
kubectl get secretstore example
kubectl describe externalsecret example
kubectl wait --for=condition=Ready externalsecret/example --timeout=2m
kubectl get secret secret-to-be-created -o name
```

I used a dummy value `bar` for `foo`. Verify rotation using a disposable fixture without printing production secrets. A container reading an environment variable needs a restart to see the update.

The initial manifest mixed v0.11.0 CRDs and a v0.10.5 controller with push, cluster store and cluster external secret reconciliation disabled. It also bound the controller to cluster-admin. For another installation use a matched release, verify the served API version and install the supported RBAC and webhook configuration. Disabling reconcilers does not restrict the service account’s permissions.
