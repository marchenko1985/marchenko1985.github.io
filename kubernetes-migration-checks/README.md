# Checking Kubernetes manifests during a move away from Octopus

I had separate PowerShell passes for Deployments, CronJobs, Services, Ingresses and autoscalers. The two questions worth keeping were whether any template variables survived deployment and whether cleaning up a manifest would actually change the cluster.

## Find placeholders without printing values

The old scan looked for literal environment values starting with `#{`. A pod could be healthy and still have a setting like `#{QueueName}`. A CronJob was particularly easy to miss because its pod template sits inside a job template.

This read-only version takes the context and namespace explicitly. It also checks init containers and placeholders embedded in longer strings.

```powershell
function Find-Placeholder($items) {
    foreach ($item in $items) {
        $pod = if ($item.kind -eq 'CronJob') {
            $item.spec.jobTemplate.spec.template.spec
        } else {
            $item.spec.template.spec
        }
        foreach ($container in @($pod.initContainers) + @($pod.containers)) {
            if (!$container) { continue }
            foreach ($entry in $container.env) {
                if ($entry.value -match '#\{[^}]+\}') {
                    [pscustomobject]@{
                        Workload = "$($item.kind)/$($item.metadata.name)"
                        Container = $container.name
                        Variable = $entry.name
                    }
                }
            }
        }
    }
}

$raw = kubectl --context demo -n apps get deployments,statefulsets,cronjobs -o json
if ($LASTEXITCODE) { throw 'Could not read workloads' }
Find-Placeholder ($raw | ConvertFrom-Json).items
```

A hit is a candidate for review. Applications can use similar syntax themselves. A clean report covers literal env entries only. It says nothing about values loaded through envFrom, secretKeyRef, mounted files or the application itself.

## Establish a clean baseline before editing

The deployment scripts compared the target with the cluster before changing YAML. That first diff matters. Otherwise an old manual change can get mixed into what looks like a harmless formatting commit.

```powershell
function Get-OverlayDiff($context, $namespace, $directory) {
    $rendered = kubectl kustomize $directory --enable-helm
    if ($LASTEXITCODE) { throw "Could not render $directory" }
    $null = $rendered | kubectl --context $context -n $namespace diff -f -
    $code = $LASTEXITCODE
    switch ($code) {
        0 { return 'Matches' }
        1 { return 'Changes' }
        default { throw "kubectl diff failed with exit code $code" }
    }
}
```

Run with PowerShell 7's default native command error handling so exit 1 reaches the switch. For a plain file use `kubectl diff -f file.yaml`. For a simple overlay use `kubectl diff -k directory`. I used the explicit render step for charts so I could tell a failed render apart from an empty diff. Only render trusted inputs. Diff needs server-side dry-run permissions and its output can contain sensitive values, so this helper discards stdout.

For a cleanup such as [reordering YAML keys](../../../2025/01/kubernetes-yq-order/README.md), I expect Matches both before and after. For an intentional change, inspect the second diff privately, check the exact rendered input with server-side dry-run and verify the live state again after rollout. Be careful with defaults. Removing an explicit probe timeout is only equivalent if the API will supply the same value.
