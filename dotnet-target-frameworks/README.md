# Count .NET target frameworks across a directory of repositories

Before planning an upgrade I wanted to know how many projects still targeted each .NET version. The original PowerShell script cloned repositories, read `TargetFramework` from each project file and grouped the values. The useful part fits in a local scan.

One project may target both `net6.0` and `net8.0`. Count it once in each group and keep the path so the next question, “Which ones are they?”, needs no second scan.

```powershell
$targets = foreach ($file in Get-ChildItem -Recurse -File -Filter '*.csproj') {
    if ($file.FullName -match '[/\\](bin|obj|\.git)[/\\]') { continue }
    $xml = [xml](Get-Content -LiteralPath $file.FullName -Raw)
    $nodes = $xml.SelectNodes("//*[local-name()='PropertyGroup']/*[local-name()='TargetFramework' or local-name()='TargetFrameworks']")
    $values = foreach ($node in $nodes) {
        foreach ($part in $node.InnerText.Split(';')) {
            if ($part.Trim()) { $part.Trim() }
        }
    }
    if (!$values) { $values = '(check imports)' }
    foreach ($value in ($values | Sort-Object -Unique)) {
        [pscustomobject]@{ Framework = $value; Project = $file.FullName }
    }
}

$targets | Group-Object Framework | Sort-Object Count -Descending |
    Select-Object Count, Name
$targets | Where-Object Framework -eq 'net6.0' | Select-Object Project
```

This answers what the files declare. Conditional groups can include inactive targets, and a project can inherit its framework from `Directory.Build.props`. A literal `$(SomeVersion)` in the report is another reason to check the evaluated properties.

For a trusted checkout with MSBuild 17.8 or later, inspect one project with `dotnet msbuild Demo.csproj -getProperty:TargetFramework,TargetFrameworks`. Pass the same configuration and properties as the build. I prefer the XML pass for a first look across unrelated repositories because it doesn't need to evaluate their build logic.

## How many repositories need a change?

My January 2023 script counted the same inventory twice. One repository containing 30 projects targeting `net6.0` and another containing just one would give me 31 projects to check but only two repositories to coordinate.

Run this after the scan above, from a directory containing one checkout per immediate subdirectory. The first path component identifies the repository. A project file directly in the parent directory has no checkout in this layout, so I skip it.

```powershell
$root = (Get-Location).Path
$inventory = foreach ($row in $targets) {
    $relative = [IO.Path]::GetRelativePath($root, $row.Project)
    $parts = $relative -split '[/\\]', 2
    if ($parts.Count -lt 2) { continue }
    [pscustomobject]@{ Repo = $parts[0]; Framework = $row.Framework }
}
$inventory | Group-Object Framework | ForEach-Object {
    [pscustomobject]@{
        Framework = $_.Name
        Projects = $_.Count
        Repositories = @($_.Group.Repo | Sort-Object -Unique).Count
    }
}
```

A repository targeting two frameworks appears in both rows. To estimate the number of repositories for a migration spanning several versions, filter the inventory to those versions first and count distinct repository names once.
