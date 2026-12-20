# Audit Octopus deployment settings across projects with PowerShell

I accumulated ten scripts while keeping Octopus projects consistent. Several had test assignments inside loops that replaced the current project or step with a fixed one. I now start by reporting candidates from one loaded deployment process.

## Find Kubernetes actions missing a revision limit

```powershell
$property = 'Octopus.Action.KubernetesContainers.RevisionHistoryLimit'
foreach ($step in $process.Steps) {
    foreach ($action in $step.Actions) {
        if ($action.IsDisabled -or $action.ActionType -ne 'Octopus.KubernetesDeployContainers') { continue }
        $limit = $action.Properties.$property
        if ($limit -ne '#{RevisionHistoryLimit}') {
            [pscustomobject]@{
                Project = $project.Name
                Step = $step.Name
                Action = $action.Name
                Current = $limit
            }
        }
    }
}
```

Explicit numeric limits and missing properties both appear. Check variable resolution before standardizing on `#{RevisionHistoryLimit}`. Limit the scan to the intended space and enabled projects. Follow pagination instead of assuming `take=1000` covers everything.

## Release snapshots and redeployment

- `POST /api/releases/{id}/snapshot-variables` changes what a later redeployment uses. Record exact release IDs and previous snapshot details.
- The IIS script selected steps targeting `iis` or `admin` and redeployed to dev1. Check every enabled step in the release before reusing that selection.
- To align development with production I followed the last successful production deployment to its release and copied `SelectedPackages` to a new release. Check channels, process versions, scoped configuration and target environment separately. Verify the deployment task result after queuing.

## Process changes

The HPA migration looked for `HorizontalPodAutoscaler` and tabs in `Octopus.Action.KubernetesContainers.CustomResourceYaml`. Fix indentation only. Replacing tabs inside quoted data can change values. Parse the result before saving.

The timezone migration parsed `Octopus.Action.KubernetesContainers.Containers` as JSON. Check for an existing `TZ` before adding one. The original choices were `Europe/Kiev` and `UTC`. Check the image for `Europe/Kyiv`. Preserve single-element arrays with `ConvertTo-Json -InputObject @($containers) -Depth 100`.

## Variables and ownership

The example had three variables named `Demo`, one default and two environment overrides. Match name and scope before modifying one. Filtering by name alone removes all overrides. Preserve the variable set version and avoid exporting sensitive values.

To find simple substitutions across action types I serialized each action and searched for references. Complex expressions and library variables still need review.

```powershell
$json = ConvertTo-Json -InputObject $action -Depth 100
[regex]::Matches($json, '#\{([\w.-]+)\}') |
    ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
```

For owner reconciliation, join the workload label `Octopus.Project.Id` to the effective `Owner` variable. Normalize whitespace and case. Inspect the pod template for Deployments and StatefulSets and the nested job template for CronJobs. Review ambiguous scopes before patching. Test one project and compare the resulting process and rollout before widening the change.
