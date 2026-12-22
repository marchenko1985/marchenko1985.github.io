# Decide which Azure Container Registry images to retain

Saving space was easy. The hard part was proving that an old tag was safe to remove. Our `2.1.23-9c4b0a9-feature1` convention included the build number, commit and branch. Several tags could still reference one manifest.

I treated the following as a union of protected references across each repository.

- `latest` and anything in use across all clusters.
- The ten newest tags overall and the ten newest from main or master. The script took ten across all branches, despite wording that suggested ten per branch.
- Tags from the previous three months.

Sort by timestamp before taking ten. A lexical sort puts build 99 ahead of 100. Resolve tags to digests and protect every digest still referenced by a retained tag, running pod or rollback target. Removing a tag and deleting the underlying manifest have different effects.

## Inventory first

```bash
kubectl get pods -A -o json |
  jq -r '.items[].status | (.containerStatuses[]?, .initContainerStatuses[]?, .ephemeralContainerStatuses[]?) | [.image, .imageID] | @tsv'
```

Run against each expected context and fail closed if any inventory fails. Also inspect templates for scaled-to-zero workloads, CronJobs, release manifests and jobs that only run intermittently. Keep the first output as a report and repeat the checks before any deletion.

I tried a PowerShell FastCGI endpoint per cluster. In that experiment even 1 GiB was insufficient. I also confused `index.sh` with `index.ps1` in `SCRIPT_FILENAME`. A read-only scheduled inventory avoids exposing cluster data through an HTTP endpoint and keeps registry changes separate from discovery.

## Which repositories have no known deployment?

An earlier Google Container Registry experiment in April 2022 asked a coarser question before looking at tags. We had two independent lists of consumers. The Octopus script walked enabled projects, deployment steps, actions and their package IDs. The Kubernetes script read the images in pod specifications. A project could be ready to deploy without a running pod, and a running pod could outlive its deployment project.

I combined those lists and compared them with the registry's repository names. The old script split each image reference at the first colon. That happened to work for a tagged image on gcr.io. Try it on `registry.example.org:5000/app/web:v7` and all you keep is the hostname.

Here is the comparison in PowerShell 7. Start with fully qualified references using the same registry hostname. For an Octopus package ID that omits the host, resolve it from the associated feed first.

```powershell
function Get-Repository([string]$image) {
    $ref = $image.Split('@')[0]
    $tag = $ref.LastIndexOf(':')
    if ($tag -gt $ref.LastIndexOf('/')) { return $ref.Substring(0, $tag) }
    return $ref
}

$registry = 'registry.example.org:5000'
$inventory = "$registry/app/web", "$registry/app/jobs", "$registry/app/old"
$podImages = @("$registry/app/web:v7")
$releaseImages = @("$registry/app/jobs@sha256:$('a' * 64)")
$used = @($podImages + $releaseImages | ForEach-Object { Get-Repository $_ })
$inventory | Where-Object { $_ -cnotin $used }
```

The only result is `registry.example.org:5000/app/old`. The jobs repository survives even though it appears only in a release. Remove the digest suffix first, then treat a colon as a tag separator only when it follows the last slash. This also handles a tag and digest on the same reference.

Keep the original references alongside this report. Stripping tags and digests is useful for the repository comparison and loses the information needed for manifest retention. If a feed cannot be resolved, a deployment variable is still a placeholder or a cluster inventory fails, stop the comparison. A missing reference is a reason to investigate, never sufficient evidence to delete.
