# Remove a retired Windows service by its service name

After retiring a Redis Sentinel instance I needed to remove the service registration. Check the machine and service name first. Use an elevated PowerShell 6 or later session on Windows.

```powershell
$env:COMPUTERNAME
Get-Service -Name redissentinel
Remove-Service -Name redissentinel -WhatIf
```

Only after confirming the service is stopped and no longer needed, repeat the last command without `-WhatIf`. In Windows PowerShell the original equivalent was the `Delete` method of `Win32_Service`. Removal does not uninstall the executable.
