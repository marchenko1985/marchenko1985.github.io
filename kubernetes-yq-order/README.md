# Put the familiar Kubernetes YAML keys first without dropping the rest

I had a PowerShell script that walked changed manifests and arranged fields in a predictable order. Different resource kinds needed different orders. A Deployment has a pod template under spec, while a CronJob puts it under spec.jobTemplate.spec.

The useful part of the formatter was a small expression in Mike Farah's yq v4. Pick the keys you recognize in the order you want, then append everything else. Using pick alone silently loses fields.

```powershell
$filter = @'
["apiVersion", "kind", "metadata", "spec", "type", "data"] as $top |
["name", "namespace", "labels", "annotations"] as $meta |
. |= (pick($top) + omit($top)) |
.metadata |= (pick($meta) + omit($meta))
'@

$files = git diff --name-only --diff-filter=AM HEAD -- '*.yaml' '*.yml'
if ($LASTEXITCODE) { throw 'Could not list changed files' }
foreach ($file in $files) {
    $count = yq eval-all '[.] | length' -- "$file"
    if ($LASTEXITCODE) { throw "Cannot parse $file" }
    if ($count -ne '1') { continue }
    $shape = yq eval '(.kind != null) and ((.metadata | tag) == "!!map")' -- "$file"
    if ($LASTEXITCODE) { throw "Cannot inspect $file" }
    if ($shape -ne 'true') { continue }
    Write-Host $file
    yq eval $filter -- "$file"
    if ($LASTEXITCODE) { throw "Cannot format $file" }
}
```

This preview covers tracked changes relative to HEAD. The original rewrote files in place and skipped multi-document streams. I kept the skip and removed the writes. Check the preview for comments, anchors and unexpected type changes before considering an in-place edit.

Try a manifest containing an extra top-level field such as `immutable: true` on a ConfigMap and a custom metadata field such as `finalizers`. Both should survive. I would compare the parsed documents before and after and run the formatter twice to check the second pass produces no diff.

Keep sequence order intact. In particular, an environment variable can refer to one declared earlier in the same container. Alphabetizing that list can change what the process receives.
