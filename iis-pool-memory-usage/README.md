# Measure IIS working set by application pool and worker PID

IIS knows the pool name and Windows knows the memory usage. Match them by PID on the same host. Run this on the IIS server with the management scripting tools installed.

```powershell
Get-CimInstance -Namespace root\WebAdministration -ClassName WorkerProcess |
    ForEach-Object {
        $worker = Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue
        if ($worker) {
            [pscustomobject]@{
                Server = $env:COMPUTERNAME
                Pool = $_.AppPoolName
                PID = $worker.Id
                WorkingSetMiB = [math]::Round($worker.WorkingSet64 / 1MB)
            }
        }
    } | ConvertTo-Json
```

During recycling two workers can serve one pool and one can disappear between calls. Working set includes shared pages.
