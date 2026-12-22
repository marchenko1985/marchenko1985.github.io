# Find the old CronJob API hiding in Octopus deployment steps

When Kubernetes stopped serving `batch/v1beta1` for CronJobs in 1.25, checking `kubectl get cronjobs -o yaml` could give a false sense of security. The cluster can return an existing object as `batch/v1` while a deployment tool still has the beta API in its saved YAML. The problem surfaces the next time the tool submits that manifest.

There were three places to look. The live CronJob told me which project to investigate. The current deployment process told me what to fix. The process snapshot attached to a release told me what a redeployment would actually submit.

## Start with the owner

In this installation Octopus labeled deployed CronJobs with the project ID. This is a useful shortcut when starting from an affected namespace.

```powershell
$items = (kubectl get cronjobs -n demo -o json | ConvertFrom-Json).items
$items | ForEach-Object {
    [pscustomobject]@{
        Name = $_.metadata.name
        Project = $_.metadata.labels.'Octopus.Project.Id'
    }
}
```

A project without a deployed CronJob won't appear. For a complete audit also enumerate the processes in the relevant Octopus space, including projects that have never deployed successfully.

## Inspect the raw YAML actions

Save one deployment process response as `process.json`. The original script restricted the steps to a specific target role and replaced a string in the entire action. Here is a read-only reconstruction. It checks each YAML document separately so a beta API on one document and a CronJob in another don't create a false match.

```powershell
$process = Get-Content process.json -Raw | ConvertFrom-Json
$field = 'Octopus.Action.KubernetesContainers.CustomResourceYaml'
foreach ($step in $process.Steps) {
    foreach ($action in $step.Actions) {
        if ($action.ActionType -ne 'Octopus.KubernetesDeployRawYaml') { continue }
        $yaml = $action.Properties.$field
        if (!$yaml) { continue }
        $index = 0
        foreach ($doc in ($yaml -split '(?m)^---[ \t]*(?:#.*)?\r?$')) {
            if (!$doc.Trim()) { continue }
            $index++
            if ($doc -cmatch '(?m)^kind:[ \t]+CronJob[ \t]*(?:#.*)?\r?$' -and
                $doc -cmatch '(?m)^apiVersion:[ \t]+batch/v1beta1[ \t]*(?:#.*)?\r?$') {
                [pscustomobject]@{
                    Step = $step.Name
                    Action = $action.Name
                    Document = $index
                }
            }
        }
    }
}
```

This deliberately narrow search handles the plain, unquoted fields in the old manifests. It can miss quoted values, indentation and Octopus substitutions. For a migration, render the same variables as the target environment and parse the resulting documents with a YAML parser. Check the [Kubernetes API migration guide](https://kubernetes.io/docs/reference/using-api/deprecation-guide/#cronjob-v125) and test the edited manifest with `kubectl apply --dry-run=server -f rendered.yaml` against the intended Kubernetes version.

## Check which release will run

The other script found a release that had already reached the target environment and attempted to redeploy it. Editing the current process alone doesn't update that release's snapshot. Inspect the snapshot or create a new release with the intended package versions and reviewed process. Check the other enabled steps too. A release selected because it contains a CronJob might also deploy unrelated workloads.

After a test rollout, inspect the submitted manifest in the task output and confirm the next scheduled execution. Seeing `batch/v1` on a fresh GET alone takes us back to the original blind spot.
