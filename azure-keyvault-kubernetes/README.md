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

## Could a rotation event trigger the same sync?

The November experiment also tried an Azure Event Grid system topic for Key Vault and a Node webhook. I found the subscription validation exchange and a separate scheduled sync. I didn't find a completed path from a new secret version to an updated Kubernetes workload.

The first surprise was the request body. With the Event Grid event schema the webhook gets an array, even for the initial validation request. The response must contain the supplied code under a different property name. This is the small part I'd reuse after authenticating the sender.

```javascript
function validationReply(events) {
  if (!Array.isArray(events)) return null
  const event = events.find(e =>
    e.eventType === "Microsoft.EventGrid.SubscriptionValidationEvent")
  const code = event?.data?.validationCode
  return typeof code === "string" && code.length
    ? { validationResponse: code }
    : null
}
```

For a validation request return HTTP 200 with that JSON object. A response containing only "ok" doesn't complete the handshake. CloudEvents uses a different validation protocol.

For the next experiment I'd subscribe to `Microsoft.KeyVault.SecretNewVersionCreated`. Authenticate deliveries, check the expected vault and allowlisted secret name, then enqueue a sync before acknowledging the notification. A validation code alone doesn't authenticate subsequent events.

Treat each event as a reason to read the latest version from the configured vault. That way a late or repeated notification can't overwrite a newer value with the old one. Keep the scheduled reconciliation as a way to recover missed events. Test by creating two versions, delivering the older notification last and checking that the workload sees the newer value without logging either secret.

Updating the Kubernetes Secret is only one step. A process reading environment variables needs a new pod. A mounted Secret volume updates eventually unless mounted with subPath, and the application still has to reread the file.

## The earlier CSI experiment used two delivery paths

In September I tried mounting a Key Vault secret as a file and exposing the same value to a legacy app through a Kubernetes Secret. The connection between the two was easy to forget. The CSI driver syncs the Kubernetes object when a pod mounts the volume. Creating the SecretProviderClass alone won't populate it.

This is the relevant fragment of the SecretProviderClass spec. It assumes the Azure provider, workload identity, vault parameters and the driver's optional Secret sync feature are configured.

```yaml
provider: azure
parameters:
  objects: |
    array:
      - |
        objectName: demo-setting
        objectType: secret
secretObjects:
  - secretName: demo-settings
    type: Opaque
    data:
      - objectName: demo-setting
        key: setting
```

Name that class `demo-vault`. In the same namespace, the pod spec connects the volume to the class and the environment variable to the synced Secret.

```yaml
volumes:
  - name: vault
    csi:
      driver: secrets-store.csi.k8s.io
      readOnly: true
      volumeAttributes:
        secretProviderClass: demo-vault
containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
      - name: vault
        mountPath: /mnt/secrets-store
        readOnly: true
    env:
      - name: SETTING
        valueFrom:
          secretKeyRef:
            name: demo-settings
            key: setting
```

The file is /mnt/secrets-store/demo-setting. If you add an object alias, use the mounted filename in secretObjects.data.objectName. Check pod events and the Secret's existence without printing its contents. The synced Secret can disappear after the last mounting pod is deleted. An environment-only consumer cannot keep that sync alive by itself. For a file-only consumer I'd remove secretObjects and the env reference entirely.
