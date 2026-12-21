# Which GitHub repositories still get human commits?

I wanted to group repositories by the year someone last worked on them. An automated dependency update can make a dormant project look active. For this inventory I used the default branch and skipped known automation authors.

This PowerShell version asks GitHub for up to 100 repositories per page and the latest 20 commits per default branch. Replace the sample bot address with the identities used by the organization. The token needs read access to the repositories you want to count.

```powershell
$org = 'example'
$ignored = @('automation@example.org')
$headers = @{ Authorization = "Bearer $env:GITHUB_TOKEN" }
$query = @'
query Inventory($org: String!, $after: String) {
  organization(login: $org) {
    repositories(first: 100, after: $after) {
      pageInfo { hasNextPage endCursor }
      nodes {
        name
        isArchived
        defaultBranchRef {
          target {
            ... on Commit {
              history(first: 20) {
                pageInfo { hasNextPage }
                nodes { committedDate author { email } }
              }
            }
          }
        }
      }
    }
  }
}
'@

$after = $null
$report = do {
    $body = @{ query = $query; variables = @{ org = $org; after = $after } }
    $result = Invoke-RestMethod -Method Post -Uri https://api.github.com/graphql `
        -Headers $headers -ContentType 'application/json' `
        -Body ($body | ConvertTo-Json -Depth 5)
    if ($result.errors) { throw ($result.errors.message -join ', ') }
    $page = $result.data.organization.repositories
    if (!$page) { throw 'No repository page returned' }
    foreach ($repo in $page.nodes) {
        if ($repo.isArchived) { continue }
        $history = $repo.defaultBranchRef.target.history
        $last = $history.nodes |
            Where-Object { $_.author.email -and $_.author.email -notin $ignored } |
            Select-Object -First 1
        $year = if ($last) {
            ([datetimeoffset]$last.committedDate).UtcDateTime.Year
        } elseif (!$history) {
            'No default branch history'
        } elseif ($history.pageInfo.hasNextPage) {
            'Check older commits'
        } else {
            'No matching author'
        }
        [pscustomobject]@{ Repository = $repo.name; Year = $year }
    }
    $after = $page.pageInfo.endCursor
} while ($page.pageInfo.hasNextPage)

$report | Group-Object Year | Sort-Object Name | Select-Object Name, Count
```

There are two independent pagination problems here. Getting the next hundred repositories does nothing for a project whose last 20 commits came from a bot. For rows marked `Check older commits`, query that repository separately and paginate its commit history until a matching author appears or history runs out.

This is a shortlist for review. An unknown bot still counts, a human using a shared identity may disappear, and work on other branches isn't represented. I wouldn't archive a repository based on this report alone.

For a different inventory using the same API, see [auditing branch protection](../../../2021/09/powershell-github-branch-protection-rules/README.md).

## How many lines changed over the last year?

An earlier PowerShell experiment used `git log --numstat` after cloning each repository. The column I had labeled additions actually subtracted deletions. I'd keep all three numbers. Run this in a clone with the full history of the branch you want to inspect.

```powershell
$since = (Get-Date).AddYears(-1).ToString('o')
$added = $removed = 0L
git log --since=$since --no-merges --numstat --pretty=tformat: HEAD -- '*.cs' '*.ts' '*.tsx' |
    ForEach-Object {
        if ($_ -match '^(\d+)\t(\d+)\t') {
            $added += [long]$Matches[1]
            $removed += [long]$Matches[2]
        }
    }
if ($LASTEXITCODE -ne 0) { throw 'git log failed' }
[pscustomobject]@{ Added = $added; Removed = $removed; Net = $added - $removed }
```

Choose the path filters for the project. Binary rows with dashes are skipped. A line added and deleted a week later contributes one to each count and zero to net. This sums the diffs of reachable non-merge commits, including side branches. Merge resolutions are excluded.

I also tried finding the last commit before the cutoff with GraphQL `history(until: $since, first: 1)` and comparing it with the branch tip. That answers a different question. A diff between snapshots can't show a change that was reverted in between. Neither measure is a productivity score.
