# Preview Kubernetes memory increases and node affinity changes with PowerShell

I used two reports before changing workloads. For memory I added 10% and rounded up to a multiple of 10 MiB. I reviewed the largest applications individually before widening the rollout. This version accepts only whole Mi quantities, since stripping Gi or treating it as 1,000 Mi gives a wrong result.

```powershell
$deployments = (kubectl get deployments -o json | ConvertFrom-Json).items
foreach ($deployment in $deployments) {
    foreach ($container in $deployment.spec.template.spec.containers) {
        $request = $container.resources.requests.memory
        $limit = $container.resources.limits.memory
        if ($request -notmatch '^\d+Mi$' -or $limit -notmatch '^\d+Mi$') { continue }
        [pscustomobject]@{
            Deployment = $deployment.metadata.name
            Container = $container.name
            RequestMi = [math]::Ceiling([decimal]($request -replace 'Mi$', '') * 11 / 100) * 10
            LimitMi = [math]::Ceiling([decimal]($limit -replace 'Mi$', '') * 11 / 100) * 10
        }
    }
}
```

## Move background workloads from app to svc

The second pass examined required node affinity. Deployments store the pod spec at `spec.template.spec` and CronJobs at `spec.jobTemplate.spec.template.spec`. The old script changed the first value in the first expression of the first term. That could silently overwrite an unrelated constraint.

```powershell
$workloads = (kubectl get deployments,cronjobs -o json | ConvertFrom-Json).items
foreach ($w in $workloads) {
    $spec = if ($w.kind -eq 'CronJob') { $w.spec.jobTemplate.spec } else { $w.spec }
    $node = $spec.template.spec.affinity.nodeAffinity
    foreach ($term in $node.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms) {
        foreach ($expr in $term.matchExpressions) {
            if ($expr.operator -eq 'In' -and $expr.values -contains 'app') {
                [pscustomobject]@{ Name = $w.metadata.name; Kind = $w.kind; Key = $expr.key; Values = $expr.values -join ',' }
            }
        }
    }
}
```

Both reports read the current namespace. Verify the label key, alternative terms and available `svc` capacity before editing workload definitions. Changing a CronJob template only affects future Jobs.
