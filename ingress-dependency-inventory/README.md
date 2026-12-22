# Which Ingress hosts might depend on an Elasticsearch endpoint?

Before changing an Elasticsearch endpoint I wanted to know which user-facing routes to check. Searching Deployment environment variables gave me workload names. I still needed to get from a workload to a URL.

The original script followed Ingress paths to Services, then used a deployment-name selector or an `app` label to guess the workload. A Service can select several labels and the Deployment name need not match any of them. A better join is to compare the **whole Service selector** with the labels on each matching Deployment's pod template.

## Trace one namespace

Save three snapshots in a private working directory. Deployment JSON can contain credentials even when no Secret resources are exported.

```sh
kubectl get deployments -n demo -o json > deployments.json
kubectl get services -n demo -o json > services.json
kubectl get ingress -n demo -o json > ingress.json
```

This PowerShell 7 reconstruction reports names and paths only. Change the hostname pattern to match your dependency.

```powershell
$deployments = (Get-Content deployments.json -Raw | ConvertFrom-Json -AsHashtable).items
$services = (Get-Content services.json -Raw | ConvertFrom-Json -AsHashtable).items
$ingresses = (Get-Content ingress.json -Raw | ConvertFrom-Json -AsHashtable).items

foreach ($d in $deployments) {
    $pod = $d.spec.template
    $hits = $pod.spec.containers.env | Where-Object {
        $_.value -match '(^|[/.])search\.example\.org([:/?#]|$)'
    }
    if (!$hits) { continue }

    foreach ($svc in $services) {
        $selector = $svc.spec.selector
        if (!$selector -or !$selector.Count -or !$pod.metadata.labels) { continue }
        $missing = $selector.Keys | Where-Object {
            $pod.metadata.labels[$_] -cne $selector[$_]
        }
        if ($missing) { continue }

        foreach ($ing in $ingresses) {
            foreach ($rule in $ing.spec.rules) {
                foreach ($path in $rule.http.paths) {
                    if ($path.backend.service.name -eq $svc.metadata.name) {
                        [pscustomobject]@{
                            Deployment = $d.metadata.name
                            Service = $svc.metadata.name
                            Hostname = $rule.host
                            Path = $path.path
                        }
                    }
                }
            }
        }
    }
}
```

For a Service selecting `app=shop,tier=api`, a worker with `app=shop,tier=worker` must drop out even if it uses the same search cluster. A Deployment with no matching Ingress could still be an important background consumer.

This is a list of candidate paths. It misses values supplied via `valueFrom`, `envFrom`, mounted files and runtime configuration. It also skips selectorless Services, default backends and other routing APIs. Check live EndpointSlices with `kubectl get endpointslices -n demo -l kubernetes.io/service-name=shop -o yaml` and verify traffic before changing anything.
