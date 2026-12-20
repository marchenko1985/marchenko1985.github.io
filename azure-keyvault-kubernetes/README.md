# Sync selected Azure Key Vault entries into a Kubernetes Secret

I tried a short PowerShell CronJob because a few applications already consumed Kubernetes Secrets. The job had two independent permissions. Workload identity let it read Azure Key Vault. Kubernetes RBAC let it update a namespaced Secret.

The [original Terraform sketch](terraform.tf.txt) shows the identity, federated credential and vault. It granted Key Vault Administrator in the lab. Limit the runtime identity to reading the required secrets. Pre-create the destination Secret and grant only `get` and `patch` on its name. The pod template needs `azure.workload.identity/use: "true"` and the annotated service account.

## Reconcile only managed fields

Acquire an access token for `https://vault.azure.net/.default` using the workload identity. The Kubernetes API expects a separate service account token. Verify the Kubernetes API certificate with the mounted CA. Treat a 403 as a permission error, never as an empty Secret.

```powershell
$changes = @{}
foreach ($name in $approvedNames) {
    $value = $valuesFromVault[$name]
    if ($null -eq $value) { throw "Missing required value for $name" }
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($value))
    if ($encoded -cne $current.data.$name) { $changes[$name] = $encoded }
}
if ($changes.Count) {
    $patch = @{ metadata = @{ resourceVersion = $current.metadata.resourceVersion }; data = $changes }
}
```

The fragment prepares a merge patch from two already loaded sources. Base64 is case-sensitive and reversible. Do not log the patch. Only send it in the changed branch. Re-read on conflict and prevent overlapping jobs. Keys removed from the vault require an explicit deletion policy.

A CronJob trades a small deployment for custom retry and rotation logic. The [operator experiment](../../12/external-secrets-operator/README.md) moved reconciliation into a controller. If a mounted file is enough, consider the CSI driver to avoid another persisted copy.
