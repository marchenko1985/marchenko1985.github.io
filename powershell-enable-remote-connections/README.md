# Powershell Enable Remote Connections

```ps1
Enable-PSRemoting

set-item wsman:\\localhost\\client\\trustedhosts \*

Enter-PSSession -ComputerName Server01 -Port 90 -Credential Domain01\\User01
```
