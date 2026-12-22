# Which Nx library should get TypeScript strict mode next?

Turning on strict mode across an Angular workspace produced too many unrelated errors at once. We had a shared configuration for migrated libraries. My June 2023 script checked which `tsconfig.json` files extended it, exported the Nx dependency graph and sorted the remaining projects by their number of dependencies.

A library with few dependencies was usually easier to tackle than a feature shell. But once ten of its dependencies have already migrated, counting all ten is misleading. The more helpful question is **which projects have no remaining dependencies in this migration?**

## Make a small queue

The old command was `npx nx dep-graph --file=/tmp/graph.json`. With newer Nx versions try `npx nx graph --file=graph.json`. Check that the export has `graph.dependencies`, with edges going from each project to its dependencies. In this PowerShell 7 reconstruction, supply the project names still in scope explicitly.

```powershell
$graph = (Get-Content ./graph.json -Raw | ConvertFrom-Json -AsHashtable).graph
$pending = @('checkout', 'prices', 'currency')

$queue = foreach ($name in $pending) {
    if (!$graph.dependencies.Contains($name)) { throw "Missing project $name" }
    $waiting = @($graph.dependencies[$name] |
        Where-Object { $_.target -in $pending } |
        Select-Object -ExpandProperty target -Unique)
    [pscustomobject]@{
        Project = $name
        Count = $waiting.Count
        WaitingFor = $waiting -join ', '
    }
}
$queue | Sort-Object Count, Project
```

Try it with this minimal `graph.json`.

```json
{"graph":{"dependencies":{
  "checkout":[{"target":"prices"},{"target":"currency"}],
  "prices":[{"target":"currency"},{"target":"npm:rxjs"}],
  "currency":[]
}}}
```

Start with `currency`. Once it passes, remove it from the pending list. Now `prices` has zero blockers even though it imports both `currency` and RxJS. The list scopes the comparison to projects we can change. A zero count says nothing about the quality of the third-party types.

If nothing has a zero count, follow the remaining edges around a cycle. Decide whether to migrate those projects together or extract the shared types first. A low count alone doesn't resolve a cycle.

## Verify the actual compiler settings

The original script used a substring in `extends` as a progress marker. That missed inherited settings and per-project overrides. For a library I would check the config used by the build, for example `npx tsc --showConfig -p libs/prices/tsconfig.lib.json`. Check individual options such as `strictNullChecks` as well as the umbrella `strict` flag.

Run the library's actual build and tests and check its consumers before crossing it off. A strict library can expose a newly nullable return type to a consumer that was relying on a narrower declaration.
