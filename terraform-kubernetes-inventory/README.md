# Which Kubernetes objects does Terraform manage?

Before changing an object with kubectl I wanted to know which Terraform configuration might change it back. I had separate directories for development, test and production. Searching the source missed resources created by modules and names derived from variables.

I started with `terraform state pull`. My script had to know the raw state's internal structure, including how the provider stored manifest values. This reconstruction uses the documented [Terraform JSON representation](https://developer.hashicorp.com/terraform/internals/json-format) from `terraform show -json` instead.

## Read one state at a time

Save [Inventory.ps1](Inventory.ps1) beside the environment directories. Use PowerShell 7 with the intended backend already initialized and the correct workspace selected in each directory. Use the state form of the command without a plan filename.

```powershell
$inventory = (Resolve-Path ./Inventory.ps1).Path
$rows = foreach ($environment in 'dev', 'test', 'prod') {
    $json = terraform "-chdir=$environment" show -json
    if ($LASTEXITCODE -ne 0) { throw "Failed to read $environment" }
    $state = ($json -join "`n") | ConvertFrom-Json -AsHashtable
    & $inventory -Environment $environment -State $state
}
$rows | Sort-Object Environment, Namespace, Kind, Name | Format-Table
$rows | Where-Object NeedsReview
```

State JSON can include secret values in clear text. Keep it out of transcripts, build logs and shared files. The script emits only the object identity, Terraform address, environment and a review flag.

## Why the object identity matters

An ordinary `kubernetes_deployment_v1` stores metadata as a block, so I read the first item in `values.metadata`. A `kubernetes_manifest` can describe a custom resource. I read the applied object's kind and metadata, falling back to the supplied manifest. Neither path needs a hardcoded namespace for cluster-scoped resources.

The original version looked at `subject` before `metadata`. That's dangerous for a RoleBinding. A binding named `read-reports` might grant access to a ServiceAccount called `reporter`. Terraform manages the binding in that state entry. Reporting the subject would suggest it also manages the account.

The script walks child modules, skips data sources and keeps the full resource address. For example, a row for a Deployment named `api` might point to `module.web.kubernetes_deployment_v1.api[0]`. That address is what I'd use to find the owning module.

The kind map covers the types in the experiment plus RoleBinding. Unknown types stay visible for review. The report is limited to the official Kubernetes provider. Helm releases, other states and resources created by controllers need separate inspection. If an environment uses multiple clusters, record the cluster identity alongside the environment before comparing rows. A state entry alone doesn't prove the object still exists in the live cluster.
