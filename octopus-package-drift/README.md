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

## Does the channel rule cover the package I am comparing?

A January 2023 verifier asked a question I would now check before comparing version ranges. Suppose the action `Deploy` uses two packages, `api` and `worker`. Seeing `Deploy` in the production channel's rules tells me nothing about `worker` if the rule mentions only `api`.

The script joined the current process to the channel definitions using **both** names. The field names differ between the two exports.

| Deployment process | Channel rule |
|---|---|
| `Steps[].Actions[].Name` | `ActionPackages[].DeploymentAction` |
| `Steps[].Actions[].Packages[].Name` | `ActionPackages[].PackageReference` |

Save the process as `process.json` and the channel list for the same project as `channels.json`. Include all pages in `Items`. The two channel names below were our convention at the time. Substitute the channels that should explicitly cover every package in your project.

```powershell
$process = Get-Content process.json -Raw | ConvertFrom-Json
$channels = (Get-Content channels.json -Raw | ConvertFrom-Json).Items

foreach ($name in 'dev', 'master') {
    $channel = @($channels | Where-Object Name -eq $name)
    if ($channel.Count -ne 1) {
        Write-Warning "Expected one channel named $name, found $($channel.Count)"
        continue
    }
    $pairs = foreach ($rule in $channel[0].Rules) { $rule.ActionPackages }
    foreach ($step in $process.Steps) {
        if ($step.IsDisabled) { continue }
        foreach ($action in $step.Actions) {
            if ($action.IsDisabled) { continue }
            foreach ($pkg in $action.Packages) {
                $match = $pairs | Where-Object {
                    $_.DeploymentAction -eq $action.Name -and
                    [string]$_.PackageReference -eq [string]$pkg.Name
                }
                if (!$match) {
                    [pscustomobject]@{
                        Channel = $name
                        Step = $step.Name
                        Action = $action.Name
                        Package = $pkg.Name
                    }
                }
            }
        }
    }
}
```

If both channels mention `Deploy/api` and only `dev` mentions `Deploy/worker`, expect one row for `master` and `worker`. The original report omitted the package name, which made two gaps on one action look identical. A missing channel now produces a separate warning.

This checks an explicit coverage convention. A missing pair can be intentional if the package is unrestricted or the action only runs in another channel. A matching pair still needs the right tag and version range. For a historical release, inspect its process snapshot before assuming today's action names applied then.
