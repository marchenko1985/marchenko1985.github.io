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
