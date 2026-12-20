# Find broken HTML in translated RESX values before publishing Web Forms pages

We had nearly a thousand translated resource files. Several pages broke even though the RESX files were valid XML. The escaped values contained invalid HTML. My first pass reported 52 parser errors, including `TagNotClosed` for missing `</ul>` tags.

This example assumes `HtmlAgilityPack.dll` is beside the PowerShell script. Parse each decoded value separately so the report includes the resource key and the line within that fragment.

```powershell
Add-Type -Path (Join-Path $PSScriptRoot 'HtmlAgilityPack.dll')
Get-ChildItem . -Recurse -File -Filter *.resx | ForEach-Object {
    $file = $_.FullName
    $xml = [xml](Get-Content -LiteralPath $file -Raw -Encoding UTF8)
    foreach ($entry in $xml.SelectNodes('/root/data[value]')) {
        $doc = New-Object HtmlAgilityPack.HtmlDocument
        $doc.LoadHtml($entry.value)
        foreach ($problem in $doc.ParseErrors) {
            [pscustomobject]@{
                File = $file
                Key = $entry.GetAttribute('name')
                Line = $problem.Line
                Column = $problem.LinePosition
                Reason = $problem.Reason
            }
        }
    }
}
```

I also tried loading complete `.ascx`, `.aspx` and `.master` files. Server-side directives and intentionally split markup need manual review. This pass complements [duplicate key detection](../../03/powershell-resx-duplicate-keys/README.md).
