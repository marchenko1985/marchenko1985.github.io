# Reject malformed UTF-8 in selected text files with a TortoiseSVN hook

My first script decoded and re-encoded files and compared bytes. That confused the optional UTF-8 byte order mark with invalid data. A strict decoder throws on malformed sequences and accepts valid UTF-8 with or without a BOM.

In **TortoiseSVN → Settings → Hook Scripts**, add a pre-commit hook scoped to the working copy. Run `powershell.exe -NoProfile -File "C:\Tools\ForceUTF8.ps1"` and select **Wait for the script to finish**. The first argument is a temporary file listing paths, one per line.

![TortoiseSVN pre-commit validation, step 1](force_utf8_tortoisesvn_settings.png)

![TortoiseSVN pre-commit validation, step 2](force_utf8_tortoisesvn_add_hook.png)

![TortoiseSVN pre-commit validation, step 3](force_utf8_tortoisesvn_error.png)

## ForceUTF8.ps1

```powershell
param([string]$PathList)
$ErrorActionPreference = 'Stop'
$utf8 = [System.Text.UTF8Encoding]::new($false, $true)
$failed = $false
foreach ($path in [IO.File]::ReadAllLines($PathList)) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { continue }
    if ([IO.Path]::GetExtension($path) -notin '.cs','.js','.xml','.md','.txt') { continue }
    try {
        $null = $utf8.GetString([IO.File]::ReadAllBytes($path))
    } catch {
        [Console]::Error.WriteLine("Cannot read as UTF-8: $path")
        $failed = $true
    }
}
if ($failed) { exit 1 }
```

Adjust the extension list for the project. Deleted files and directories are skipped. This local hook checks byte validity. It cannot identify the intended encoding when the bytes happen to be valid in multiple encodings.
