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
