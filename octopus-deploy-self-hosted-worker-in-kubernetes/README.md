# Move Octopus deployment work into a Kubernetes worker pool

The hosted workers had no stable source IP for our allowlist. A polling Tentacle inside Kubernetes could use the cluster’s network path and reach internal services for integration checks. A stable outbound IP still depends on the cluster egress configuration.

I based the image on `octopusdeploy/tentacle:6.2.218` and added PowerShell, kubectl and Helm. The worker polled the Octopus server on port 10943. The pod name became the worker identity, so I used a single-replica StatefulSet to keep `octoworker-0` across restarts. Check for stale registrations and persistence of the identity after rescheduling.

## Move one deployment first

Register with a dedicated `TargetWorkerPool` and inject `ServerApiKey` at runtime from a secret. Use a narrowly scoped service account. The archived manifest used privileged mode and an unpinned image. Neither belongs in a default worker deployment.

Switch one step from the dynamic pool and verify which worker executes it. We used an environment-scoped `octoworker` variable for clusters with different pool names. Before bulk migration, export the processes and report candidate actions.

```powershell
foreach ($step in $process.Steps) {
    if ($step.Properties.'Octopus.Action.TargetRoles' -ne 'kube-azure') { continue }
    foreach ($action in $step.Actions) {
        if ($action.IsDisabled -or $action.WorkerPoolId -or $action.WorkerPoolVariable) { continue }
        if ($action.ActionType -match '^Octopus\.KubernetesDeploy(Containers|RawYaml|Service|Secret|Ingress|ConfigMap)$') {
            [pscustomobject]@{ Step = $step.Name; Action = $action.Name; PoolVariable = 'octoworker' }
        }
    }
}
```

Run this against a loaded process from an enabled project. The original migration wrote `WorkerPoolVariable` immediately. This version only reports candidates and preserves explicit selections. Restore the exported settings if a deployment requires rollback.

[Octopus worker walkthrough](https://octopus.com/blog/kubernetes-workers)
