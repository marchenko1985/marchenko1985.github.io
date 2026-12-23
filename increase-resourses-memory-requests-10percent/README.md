# Estimate Kubernetes requests and limits from a week of Prometheus samples

## Which containers have no CPU request?

Before comparing requests with usage, I want to see what each Deployment actually declares. My first PowerShell query selected `containers[0]`. That made a sidecar with no request invisible whenever the main container had one.

This version of the query prints namespace, deployment, container and CPU request as tab-separated columns. Save the JSON to rerun the report against the same snapshot.

```sh
kubectl get deployments -A -o json > deployments.json
jq -r '
  .items[] as $d
  | $d.spec.template.spec.containers[]
  | [$d.metadata.namespace, $d.metadata.name, .name,
     (.resources.requests.cpu // "unset")]
  | @tsv
' deployments.json
```

For example, a two-container pod template might produce the following rows.

```text
shop    checkout    api      250m
shop    checkout    proxy    unset
```

Here `250m` is a quarter of a CPU per replica. An unset value in the template does not establish what a running Pod requested. Admission defaults can fill it in. Check the actual Pod spec before using the report for capacity planning. This query only visits regular containers. Sidecars declared under `initContainers` need a separate check.

## Preview a 10% memory increase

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

## Which containers actually need a change?

The emergency increase above starts with a configured number. The June 2022 sizing scripts asked a different question. What would we request for a replica if we started with observed usage?

One script followed memory pressure alerts and looked at peak usage. A sibling followed waste alerts and looked at averages. The later version calculated both a scheduling request and a candidate limit. This distinction matters for a service that is quiet all week except for one large export.

### Separate normal load from peaks

Here are the memory queries with example labels. Run them as instant queries at the end of the week. Each series is summarized first, then the results are combined across replicas.

```promql
avg(avg_over_time(container_memory_usage_bytes{
  namespace="demo", pod=~"catalog-[a-z0-9]+-[a-z0-9]+", container="api"
}[1w])) / 1024 / 1024
```

```promql
max(max_over_time(container_memory_usage_bytes{
  namespace="demo", pod=~"catalog-[a-z0-9]+-[a-z0-9]+", container="api"
}[1w])) / 1024 / 1024
```

The first number is the mean of series means in MiB. A short-lived pod gets as much weight as a week-old pod. The second is the largest scraped sample on any replica. The historical rule added 20% to that peak for the memory limit. The metric includes cache. Inspect working set, restarts and OOM kills too, since an existing limit can hide demand.

Check the matching series before aggregating. A name prefix can include another deployment. Restrict the cluster when querying shared storage, exclude sidecars and verify ownership against the ReplicaSet. The alert scripts skipped ambiguous deployment matches and checked the Octopus project before attempting a change.

### The five-minute window had a forty-minute gap between evaluations

For CPU the original PowerShell called /api/v1/query_range twice over seven days. For each evaluation time it calculated the average and the busiest replica in millicores.

```promql
1000 * avg(rate(container_cpu_usage_seconds_total{
  namespace="demo", pod=~"catalog-[a-z0-9]+-[a-z0-9]+", container="api"
}[5m]))
```

Repeat with max in place of avg. Take the mean of the first series for the request and the maximum of the second for the limit. Apply 20% headroom and a floor of 500m to the limit.

The saved step was 2,419 seconds. Two consecutive five-minute windows therefore left **35 minutes and 19 seconds uncovered**. A burst at 12:15 could disappear between evaluations at 12:00 and 12:40:19. I would use a step of 300 seconds or less, then inspect throttling separately. Even overlapping windows smooth short bursts.

### Preview the policy without changing a cluster

This PowerShell 7 reconstruction rounds up once at the end. The original rounded some inputs earlier. Replace the synthetic values with the query results after checking for missing intervals and invalid samples.

```powershell
function Round-Up10([double]$value) {
    if (-not [double]::IsFinite($value) -or $value -le 0) {
        throw 'Review missing, zero or invalid measurements'
    }
    10 * [math]::Ceiling($value / 10)
}

# Synthetic results for one container across its replicas.
$meanMi = 123.4
$peakMi = 203
$meanCpuSamples = @(80, 120, 130)  # millicores
$peakCpuSamples = @(180, 340, 410)

if (!$meanCpuSamples.Count -or !$peakCpuSamples.Count) { throw 'No CPU samples' }
$meanCpu = ($meanCpuSamples | Measure-Object -Average).Average
$peakCpu = ($peakCpuSamples | Measure-Object -Maximum).Maximum

[pscustomobject]@{
    RequestMi = Round-Up10 $meanMi
    LimitMi   = Round-Up10 ($peakMi * 1.2)
    RequestM  = Round-Up10 $meanCpu
    LimitM    = Round-Up10 ([math]::Max(500, $peakCpu * 1.2))
}
```

The example returned requests of 130Mi and 110m, with limits of 250Mi and 500m. The 410m peak times 1.2 gives 492m, so the floor wins. A 680m peak would instead give 820m after rounding.

These are candidates for review. A CPU utilization HPA uses the request as its denominator. At 100m usage, lowering a request from 200m to 100m changes reported utilization from 50% to 100% with identical traffic. Check the scaling target before changing requests. A CPU limit can also throttle latency-sensitive work. Review whether one is appropriate independently of the request.

Compare with a representative busy week and test one deployment first. Change the deployment source so a release preserves the decision. Watch scheduling failures, OOM kills, latency, CPU throttling and replica counts before applying the same rule more widely.
