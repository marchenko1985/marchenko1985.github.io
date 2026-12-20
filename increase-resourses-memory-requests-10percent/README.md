# Preview a 10% memory increase for Kubernetes Deployments

I needed to raise requests and limits quickly. The old script skipped missing values and Gi quantities and rounded Mi values up to the next 10 Mi. The original patch also set `limits.cpu` to null, which could remove an unrelated limit. This preview reports only memory and deliberately handles integral Mi values.

```powershell
$json = kubectl get deployments -o json
if ($LASTEXITCODE -ne 0) { throw 'Unable to read deployments' }
foreach ($deployment in ($json | ConvertFrom-Json).items) {
    foreach ($container in $deployment.spec.template.spec.containers) {
        $request = $container.resources.requests.memory
        $limit = $container.resources.limits.memory
        if ($request -notmatch '^[0-9]+Mi$' -or $limit -notmatch '^[0-9]+Mi$') { continue }
        [pscustomobject]@{
            Deployment = $deployment.metadata.name
            Container = $container.name
            RequestMi = [math]::Ceiling([decimal]($request -replace 'Mi$','') * 11 / 100) * 10
            LimitMi = [math]::Ceiling([decimal]($limit -replace 'Mi$','') * 11 / 100) * 10
        }
    }
}
```

For 128 Mi the target is 140.8 Mi, rounded to 150 Mi. The increase can therefore exceed 10%. Check the namespace, replica counts, quotas and rollout capacity before editing the deployment source.
