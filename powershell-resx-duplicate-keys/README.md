# Find case-insensitive duplicate keys in ASP.NET RESX files

A Web Forms build reported `Unknown server control` after localization changes. Visual Studio did not always flag keys that differed only in case. Group names within each file so a key shared across languages is not reported as a duplicate.

```powershell
Get-ChildItem -Path . -Filter *.resx -File -Recurse | ForEach-Object {
    $file = $_.FullName
    $xml = [xml](Get-Content -LiteralPath $file -Raw -Encoding UTF8)
    $xml.SelectNodes('/root/data') |
        Group-Object { $_.GetAttribute('name') } |
        Where-Object Count -gt 1 |
        ForEach-Object {
            [pscustomobject]@{
                File = $file
                Count = $_.Count
                Keys = ($_.Group | ForEach-Object { $_.GetAttribute('name') }) -join ', '
            }
        }
}
```

`Group-Object` is case-insensitive by default. Test with `Title` and `title` in one file, then put them in separate language files. See also [checking HTML in resource values](../../04/check-html-markup-in-resx-files/README.md).
