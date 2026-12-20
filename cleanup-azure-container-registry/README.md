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
