# Group Windows processes by total working set in PowerShell

For a browser running several processes I wanted one row per process name. Sum the bytes before rounding and sort numerically.

```powershell
Get-Process | Group-Object ProcessName |
    Select-Object Name, Count, @{Name='MiB'; Expression={
        [math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB, 1)
    }} | Sort-Object MiB -Descending
```

Shared pages may be counted in more than one process. Use `PrivateMemorySize64` for private committed memory, which can include nonresident pages.
