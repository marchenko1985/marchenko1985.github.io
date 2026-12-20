# Watch a Redis custom resource from a PowerShell shell-operator hook

I wanted to see how far I could get with [Flant shell-operator](https://github.com/flant/shell-operator) before writing a controller. Running the hook with `--config` prints its watch configuration. On an event the hook receives a path in `BINDING_CONTEXT_PATH`. Read the JSON array from that file.

```powershell
$items = Get-Content -LiteralPath $env:BINDING_CONTEXT_PATH -Raw | ConvertFrom-Json
foreach ($item in $items) {
    if ($item.object.kind -ne 'Redis') { continue }
    $resource = $item.object
    [pscustomobject]@{
        Event = $item.watchEvent
        Namespace = $resource.metadata.namespace
        Name = $resource.metadata.name
        Replicas = $resource.spec.replicas
        Memory = $resource.spec.memory
    }
}
```

The lab installed a namespaced `redis.io/v1` CRD and ran the hook from a ConfigMap in namespace `oper`. The operator image must include PowerShell. Its service account needs get, list and watch on the custom resources. The following object triggered the log output.

```yaml
apiVersion: redis.io/v1
kind: Redis
metadata:
  name: demo
  namespace: oper
spec:
  replicas: 1
  memory: 200
```

I experimented with creating a Deployment on Added, scaling on Modified and deleting on Deleted. That did not apply the memory setting or configure Redis replication. Replayed events, startup synchronization and preexisting Deployments need a reconciliation loop that verifies ownership before changing anything. The experiment confirmed event delivery only.
