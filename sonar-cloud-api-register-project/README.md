# Register a GitHub repository in SonarCloud before its first analysis

I wanted a .NET 6 GitHub Actions workflow to derive the project key and register the project once. My example used GitHub organization `contoso`, repository `demo`, Sonar organization `acme` and project key `contoso_demo`. The organization names are independent.

| Step in the original [Web API](https://sonarcloud.io/web_api) | Parameters or check |
| --- | --- |
| `GET /api/projects/search` | Set `organization=acme` and `q=demo`. Compare the exact key in the result. |
| `POST /api/projects/create` | For an absent key use `organization=acme`, `name=demo` and `project=contoso_demo`. |
| `GET /api/project_branches/list` | Supply `project=contoso_demo` and inspect which branch is marked main. |
| `POST /api/project_branches/rename` | With a verified naming mismatch and no conflict, supply `project=contoso_demo` and `name=main`. |

An empty search and a failed request are different outcomes. I saw `The 'organization' parameter is missing` when the organization was omitted. If two builds race to create the project, read the exact key again before deciding what failed.

My GitHub default was `main` while Sonar expected `master`. I originally deleted a conflicting branch before renaming. That can lose analysis history. Check the current main-branch controls and preserve existing analysis first. `git symbolic-ref --short refs/remotes/origin/HEAD` shows the local remote default when available. A shallow Actions checkout can lack that reference.

The [TypeScript prototype](sonar.ts) records the original API flow. Review its branch operations before use and supply credentials privately.

## Finding gaps across an organization

In June 2025 I came back to this from the opposite direction. Which active GitHub repositories still needed a Sonar project, and which archived repositories still had one? This was an inventory check. It didn't measure test coverage.

The original script paged through GitHub but only fetched the first 500 Sonar projects. A missing second page could produce a convincing list of false positives. Fetch all pages from both services first and stop on API errors. For Sonar's projects search, use the same organization and increase `p` until the number of collected components reaches `paging.total`.

With `$repos` holding GitHub repository objects and `$projects` holding the combined Sonar components, the comparison fits in a few lines.

```powershell
$keys = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($project in $projects) { [void]$keys.Add($project.key) }
foreach ($repo in $repos) {
    $key = "contoso_$($repo.name)"
    $exists = $keys.Contains($key)
    if (!$repo.archived -and !$exists) {
        [pscustomobject]@{ Key = $key; Review = 'Missing project' }
    } elseif ($repo.archived -and $exists) {
        [pscustomobject]@{ Key = $key; Review = 'Archived repository' }
    }
}
```

This assumes the original key convention. Check renamed repositories, monorepos and manually assigned keys before acting. An archived repository may still need its analysis history.
