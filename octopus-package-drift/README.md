# Compare the packages deployed to two Octopus environments

I wanted a development environment to run the package versions already deployed to production. Comparing release numbers was the wrong first question. A release can select several packages, and two differently numbered releases can select exactly the same versions.

The original PowerShell script looked up the last successful deployment in each environment for each enabled project, followed the release IDs and compared `SelectedPackages`. I would keep that comparison separate from any deployment.

## Match by action and package reference

For one project, export the two release objects as `source.json` and `target.json`. Use the same tenant and deployment scope. A missing successful deployment is a separate finding. Don't silently substitute the latest release in the project.

The original nested loop only caught changes when both sides contained the same action and package reference. A removed worker or a newly added migration step never matched. This PowerShell version compares the union of both sets.

```powershell
function Get-PackageIndex($release) {
    $index = @{}
    foreach ($p in $release.SelectedPackages) {
        $key = ConvertTo-Json -Compress -InputObject @(
            $p.ActionName, $p.PackageReferenceName
        )
        if ($index.ContainsKey($key)) { throw "Ambiguous selection $key" }
        $index[$key] = $p.Version
    }
    return $index
}

$source = Get-PackageIndex (Get-Content source.json -Raw | ConvertFrom-Json)
$target = Get-PackageIndex (Get-Content target.json -Raw | ConvertFrom-Json)
$keys = @($source.Keys) + @($target.Keys) | Sort-Object -Unique
foreach ($key in $keys) {
    $state = if (!$target.ContainsKey($key)) { 'source only' }
             elseif (!$source.ContainsKey($key)) { 'target only' }
             elseif ($source[$key] -cne $target[$key]) { 'version changed' }
             else { continue }
    [pscustomobject]@{
        Selection = $key
        Source = $source[$key]
        Target = $target[$key]
        State = $state
    }
}
```

For example, a selection like `{"ActionName":"Deploy","PackageReferenceName":"api","Version":"2.4.0"}` belongs inside the release's `SelectedPackages` array. If the target has `2.3.0` for that pair and an extra `worker` reference, expect two rows. An action rename also appears as two unmatched entries.

## Why I would stop at a report first

The script went further and tried to create a new release using the production selections and a dated sync suffix. Octopus rejected some packages because their versions did not satisfy the selected channel's rules. That is a useful signal to check the channel, package availability and deployment process before automating promotion.

A new release can snapshot a different process and variables even with identical package versions. A package reference might even point at a different package ID after a process change. Compare those snapshots separately. Where the lifecycle permits it, promoting the existing release preserves more of the original context. See also [auditing Octopus deployment settings](../../../2024/07/octopus-powershell-scripts/README.md).

## A branch rename changed the version boundaries too

When revisiting an April 2023 migration from `master` to `main`, I found a second reason a package could stop matching a channel. The PowerShell script updated channel names and tag expressions. In the same loop it rewrote every version range starting with `(` and ending with `]`, even for rules whose tags never mentioned the old branch.

For a rule covering one major version, the punctuation changes two decisions.

| Package version | Original `(1.0.0,2.0.0]` | Rewritten `[1.0.0,2.0.0)` |
|---|---|---|
| 1.0.0 | Excluded | Included |
| 1.5.0 | Included | Included |
| 2.0.0 | Included | Excluded |

Testing only a version in the middle would miss both changes. I would inventory the rules before the rename and review the tag expressions independently of the version ranges. Given a channel list response saved as `channels.json`, this reports the affected rules without modifying them.

```powershell
$channels = (Get-Content channels.json -Raw | ConvertFrom-Json).Items
foreach ($channel in $channels) {
    foreach ($rule in $channel.Rules) {
        $range = [string]$rule.VersionRange
        $boundaryChange = $range.StartsWith('(') -and $range.EndsWith(']')
        if ($channel.Name -eq 'master' -or $rule.Tag -match 'master' -or $boundaryChange) {
            [pscustomobject]@{
                Channel = $channel.Name
                TagPattern = $rule.Tag
                VersionRange = $range
                OldScriptWouldChangeBounds = $boundaryChange
            }
        }
    }
}
```

Repeat for every page of results. A tag pattern can be a regular expression, so a substring match only identifies something to review. For a branch-only migration, preserve the range verbatim and test representative old and new package tags in addition to both endpoints.
