# Finding the Windows process listening on TCP port 80

On Windows with the NetTCPIP module, filter the local port and state before looking up the process. This covers listeners bound to specific addresses as well as wildcard addresses.

```powershell
Get-NetTCPConnection -LocalPort 80 -State Listen |
    Select-Object -ExpandProperty OwningProcess -Unique |
    ForEach-Object { Get-Process -Id $_ } |
    Select-Object Id, ProcessName, Path
```

The path may be unavailable without permission to inspect the process. If the owner is PID 4 (`System`), check `netsh http show servicestate` for HTTP.sys registrations.

On older Windows versions the last column of `netstat -ano` is the PID. In an English command prompt:

```cmd
netstat -ano -p tcp | findstr /R /C:":80 .*LISTENING"
```

The space after `:80` matters. The old substring match also found ports such as 8080.
