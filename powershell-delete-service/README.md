# Powershell uninstall service

```ps1
$service = Get-WmiObject -Class Win32\_Service -Filter "Name='redissentinel'"

$service.delete()
```
