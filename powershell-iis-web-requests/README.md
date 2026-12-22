# Show the current IIS pipeline stage for long-running requests

The `WebAdministration` module exposes the current stage as a numeric attribute. I mapped the values to names and sorted the slowest requests first. Compare elapsed time with time spent in the current module to decide where to investigate.

```powershell
Import-Module WebAdministration
$states = @{
    1 = 'BeginRequest'
    2 = 'AuthenticateRequest'
    4 = 'AuthorizeRequest'
    8 = 'ResolveRequestCache'
    16 = 'MapRequestHandler'
    32 = 'AcquireRequestState'
    64 = 'PreExecuteRequestHandler'
    128 = 'ExecuteRequestHandler'
    256 = 'ReleaseRequestState'
    512 = 'UpdateRequestCache'
    1024 = 'LogRequest'
    2048 = 'EndRequest'
    536870912 = 'SendResponse'
}
Get-WebRequest |
    Sort-Object timeElapsed -Descending |
    Select-Object timeElapsed, timeInState, timeInModule, currentModule, @{
        Name = 'PipelineState'
        Expression = {
            $value = ($_.Attributes | Where-Object Name -eq 'pipeLineState').Value
            if ($states.ContainsKey([int]$value)) { $states[[int]$value] }
            else { "Unknown ($value)" }
        }
    }, url
```

This is a snapshot of active requests. Use IIS logs or tracing for completed requests. Remove sensitive query parameters before sharing output.

## Which worker owns the request?

When a pool has several workers, I also want the process ID. My C# version used `Microsoft.Web.Administration` to enumerate each worker's active requests every ten seconds. Here is one sample using the same API from an elevated Windows PowerShell session on the IIS server with Request Monitor installed.

```powershell
Add-Type -Path "$env:windir\System32\inetsrv\Microsoft.Web.Administration.dll"
$manager = New-Object Microsoft.Web.Administration.ServerManager
try {
    foreach ($worker in $manager.WorkerProcesses) {
        foreach ($request in $worker.GetRequests(0)) {
            [pscustomobject]@{
                Pool = $worker.AppPoolName
                ProcessId = $worker.ProcessId
                RequestId = $request.RequestId
                Stage = $request.PipelineState.ToString()
                Module = $request.CurrentModule
                ElapsedMs = $request.TimeElapsed
                ModuleMs = $request.TimeInModule
            }
        }
    }
} finally {
    $manager.Dispose()
}
```

Zero is the minimum elapsed time in milliseconds. Pass `5000` to see only requests running for at least five seconds. Compare the same process and request IDs across samples. If elapsed time keeps growing while the module changes, a single snapshot could have blamed whichever module happened to be active at that instant.
