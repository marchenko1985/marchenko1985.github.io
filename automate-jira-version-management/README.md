# Find the next unreleased Jira version from a deployed build

Our team knew the deployed version but often forgot to create the next release in Jira. The original script read the current number from `version.aspx`. I used `[version]` because lexicographic sorting puts `71.10` before `71.5`.

This read-only example assumes a two-part numeric release scheme, Jira REST API v2 and authenticated headers supplied separately. It returns a proposed creation payload only if no later active version exists.

```powershell
$current = [version]'71.5'
$base = 'https://jira.example.com/rest/api/2'
$versions = Invoke-RestMethod -Uri "$base/project/RUA/versions" -Headers $headers
$later = foreach ($item in $versions) {
    $number = $item.name -as [version]
    if ($number -and $number -gt $current -and !$item.archived -and !$item.released) {
        $item
    }
}
if (!$later) {
    $name = "$($current.Major).$($current.Minor + 1)"
    if ($name -notin $versions.name) {
        @{ name = $name; projectId = 10040 } | ConvertTo-Json
    }
}
```

The example project ID must match the Jira installation. Creation used `POST /version`. Releasing an existing version used `PUT /version/{id}` with `released=true` and a `yyyy-MM-dd` release date. Recheck the server immediately before writing because another run may have created the same version. Names with prerelease suffixes need a different parser.
