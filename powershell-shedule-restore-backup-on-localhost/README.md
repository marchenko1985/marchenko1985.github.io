# Stage the newest RAR backup for a local development site

I scheduled a copy of the latest image archive from a server share so I could refresh my local site. My first script sorted by filename, reused one temporary file and reported success when 7-Zip existed. An earlier copy could survive a failed transfer, and extraction itself could fail.

This revision picks the most recently modified archive. If the backup system preserves older timestamps during a copy, use its completion marker or naming convention instead. Point it at a share of completed, trusted backups.

```powershell
param(
    [Parameter(Mandatory)] [string] $Source,
    [string] $SevenZip = 'C:\Program Files\7-Zip\7z.exe'
)

$ErrorActionPreference = 'Stop'
$archive = Get-ChildItem -LiteralPath $Source -Filter '*.rar' -File |
    Sort-Object LastWriteTimeUtc -Descending |
    Select-Object -First 1
if (!$archive) { throw 'No RAR backups found' }
if (!(Test-Path -LiteralPath $SevenZip -PathType Leaf)) { throw '7-Zip is missing' }

$stage = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $stage | Out-Null
$copy = Join-Path $stage 'backup.rar'
Copy-Item -LiteralPath $archive.FullName -Destination $copy
$output = Join-Path $stage 'files'
& $SevenZip x $copy "-o$output"
if ($LASTEXITCODE -ne 0) { throw "7-Zip returned $LASTEXITCODE" }
Write-Output "Extracted $($archive.Name) to $output"
```

The old Task Scheduler job extracted straight into the web root and emailed a status report. This version stops at a fresh staging folder so I can check the files before replacing anything. A scheduled account needs share access. The example assumes unattended extraction without a password prompt and leaves cleanup to the caller.
