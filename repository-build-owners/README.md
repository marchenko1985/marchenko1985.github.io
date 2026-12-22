# Who should look at a broken build across a fleet of repositories?

I had three separate problems. Find the repositories worth building, see which ones still compile on a clean machine and work out who could fix the failures. A fourth script started with the same ownership question from the opposite end, by looking at running Kubernetes workloads.

## Choose the candidates

The first PowerShell script walked the GitHub REST repository list in pages of 100, excluded archived and disabled repositories and cloned the rest. The build script switched to GraphQL to get language information with the repository names. Here's the shape of that query with the organization supplied as a variable.

```graphql
query Repositories($org: String!, $after: String) {
  organization(login: $org) {
    repositories(first: 100, after: $after) {
      pageInfo { hasNextPage endCursor }
      nodes {
        nameWithOwner
        isArchived
        isDisabled
        languages(first: 20, orderBy: { field: SIZE, direction: DESC }) {
          nodes { name }
        }
      }
    }
  }
}
```

Start with a null cursor. After each successful page pass endCursor as after until hasNextPage is false. Check the GraphQL errors array before treating a partial response as the complete inventory.

The original filter required C# and excluded ASP.NET. That was a shortcut for a specific collection of repositories. A language label doesn't tell me which SDK or build entry point to use. Today I'd keep that filter as a hint and record a separate reason for each skipped repository.

## Keep the failures attributable

The initial loop ran dotnet build in each checkout and collected nonzero exit codes. That made a missing SDK, a private feed outage and a compiler error look identical. Preserve the commit and a separate log per attempt. Here's a local version for trusted checkouts on an isolated build worker. Building a project can execute repository code.

```powershell
function Test-Checkout($directory, $logFile) {
    Push-Location -LiteralPath $directory -ErrorAction Stop
    try {
        $commit = git rev-parse HEAD
        if ($LASTEXITCODE) { throw "Cannot identify $directory" }
        dotnet build --nologo *> $logFile
        $code = $LASTEXITCODE
        [pscustomobject]@{
            Directory = $directory
            Commit = $commit
            ExitCode = $code
            Log = $logFile
        }
    } finally {
        Pop-Location
    }
}
```

Give logFile an absolute path outside the checkout. Use a fresh checkout or verify the working tree is clean. If several solutions exist, choose the intended one explicitly. Group recurring infrastructure failures before contacting any teams. A hundred failures caused by one unavailable feed need one investigation.

## Compare repository and deployment ownership

The original scripts decoded CODEOWNERS from GitHub's base64 contents response and split lines to find likely contacts. Another pass linked workload annotations and deployment project IDs to an ownership directory. The resulting list fed an issue creation step.

A repository can have several owners. A simple fallback is to report the last catch-all rule as a hint and leave path-specific rules to GitHub. In particular, a later rule can override the catch-all for the file that actually failed.

```powershell
function Get-DefaultOwners([string[]]$lines) {
    $owners = @()
    foreach ($line in $lines) {
        if ($line -match '^\s*\*(?:\s+|$)') {
            $owners = @($line.Trim() -split '\s+' | Select-Object -Skip 1)
        }
    }
    $owners
}

function Get-WorkloadOwners($items) {
    foreach ($item in $items) {
        $meta = $item.metadata
        [pscustomobject]@{
            Namespace = $meta.namespace
            Workload = "$($item.kind)/$($meta.name)"
            Owner = $meta.annotations.owner
            Project = $meta.labels.'Octopus.Project.Id'
        }
    }
}
```

For example, pass `@('* @demo/core', '/web/ @demo/ui', '* @demo/platform')` to Get-DefaultOwners. It returns @demo/platform. To populate the workload side, read Deployments, StatefulSets and DaemonSets with kubectl get and convert the JSON items in PowerShell.

Join through an explicit repository-to-project mapping. One repository may deploy several services, and the workload name might differ from the repository name. Keep missing and conflicting ownership visible. I'd review those rows before opening tickets, especially after a team rename.
