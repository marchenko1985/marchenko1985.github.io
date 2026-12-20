# Putting Windows to sleep from the command line

The shortcut I saved in 2010 was `rundll32.exe powrprof.dll,SetSuspendState 0,1,0`. It can hibernate the machine unexpectedly. `SetSuspendState` takes three Boolean arguments and does not have the callback signature that `rundll32` expects.

On Windows, check `powercfg /a` for supported sleep states. To explicitly request sleep in Windows PowerShell, save your work first and call the typed Windows Forms API.

```powershell
Add-Type -AssemblyName System.Windows.Forms
[System.Windows.Forms.Application]::SetSuspendState(
    [System.Windows.Forms.PowerState]::Suspend,
    $false,
    $false
)
```

The Boolean arguments leave forced suspension and disabling wake events off. Available sleep states still depend on hardware and power policy.
