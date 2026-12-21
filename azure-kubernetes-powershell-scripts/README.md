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

## Can a node selector replace the affinity rule?

In May 2025 I tried simplifying the manifests with yq. The quick script copied the first pool value into a new node selector and removed node affinity. That's only equivalent in a narrow case. For example, this single equality can move.

```yaml
affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
        - matchExpressions:
            - key: poolDestination
              operator: In
              values: [svc]
```

```yaml
nodeSelector:
  poolDestination: svc
```

Check all of the following before editing the pod spec.

- Multiple terms are alternatives. Multiple expressions in one term are cumulative. A plain selector requires every label to match and can't express several acceptable pools.
- Preserve other node affinity rules, including preferences and matchFields. Keep pod affinity and anti-affinity intact. Merge existing selector keys and stop on conflicting values.
- The script also added Linux and amd64 constraints. Those narrow the eligible nodes. Only include them when required by the workload.

I would render the final manifests and use `kubectl diff -k path/to/overlay` for Kustomize or `kubectl diff -f manifest.yml` for a plain manifest. Inspect the resulting pod spec before applying changes.

## CronJob history and retries are separate

A companion script changed three different levels of a CronJob. This fragment shows where the fields belong.

```yaml
spec:
  successfulJobsHistoryLimit: 0
  failedJobsHistoryLimit: 1
  jobTemplate:
    spec:
      ttlSecondsAfterFinished: 3600
      backoffLimit: 1
      template:
        spec:
          restartPolicy: Never
```

With these example settings the CronJob controller can remove a successful Job immediately. The TTL controller can remove even the last failed Job after an hour. Keeping one failure in the history limit doesn't guarantee it will still be there tomorrow. Export logs before choosing short retention. A failed container won't restart in the same pod with Never, but the Job controller can still create a replacement pod subject to its retry limit.
