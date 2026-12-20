# Rank IIS worker processes by working set across Windows servers

I joined IIS’s `WorkerProcess` WMI class to `Get-Process` using both hostname and PID. A PID is only unique on its own machine. This version uses `WorkingSet64` and keeps numeric values until after sorting.

```powershell
Get-WmiObject -ComputerName SRV01,SRV02,SRV03,SRV04 -Namespace 'root\WebAdministration' -Class WorkerProcess |
    Select-Object PSComputerName, AppPoolName, ProcessId, @{
        Name = 'WorkingSetMiB'
        Expression = {
            $worker = Get-Process -Id $_.ProcessId -ComputerName $_.PSComputerName
            if ($worker) { [math]::Round($worker.WorkingSet64 / 1MB) }
        }
    } |
    Sort-Object WorkingSetMiB -Descending
```

This uses Windows PowerShell and the IIS WMI provider. During recycling a pool can have two processes, or one can disappear between queries. Each row is one process. Summing working sets can double-count shared pages.
