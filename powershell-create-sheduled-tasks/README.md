# Schedule two actions in a single Windows task

I needed the same import tool to run with arguments 1 and 2 every evening. Task Scheduler runs the action array in order. This version uses an interactive account and requires the user to be logged on.

```powershell
$dir = 'C:\Program Files\Example\Import'
$actions = foreach ($step in 1, 2) {
    New-ScheduledTaskAction -WorkingDirectory $dir -Execute "$dir\Import.exe" -Argument "$step"
}
$trigger = New-ScheduledTaskTrigger -Daily -At 8pm
$principal = New-ScheduledTaskPrincipal -UserId (whoami) -LogonType Interactive
Register-ScheduledTask -TaskName 'ExampleImport' -Principal $principal -Action $actions -Trigger $trigger
```

For unattended work choose an account with only the required permissions. If step two depends on success, wrap both calls in a script that checks the first exit code.
