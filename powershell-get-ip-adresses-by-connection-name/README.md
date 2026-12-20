# Get IPv4 addresses for a named Windows network adapter

The connection name shown in Windows was `lan`. On Windows 7 I used `Win32_NetworkAdapter.NetConnectionID` to find the adapter index and queried `Win32_NetworkAdapterConfiguration` for its addresses. The array can include IPv6 and multiple IPv4 addresses.

```powershell
$name = 'lan'
$adapter = Get-WmiObject Win32_NetworkAdapter | Where-Object NetConnectionID -eq $name
foreach ($item in $adapter) {
    $config = Get-WmiObject Win32_NetworkAdapterConfiguration -Filter "Index=$($item.Index)"
    foreach ($address in $config.IPAddress) {
        if ($address -and ([ipaddress]$address).AddressFamily -eq 'InterNetwork') {
            $address
        }
    }
}
```

That example uses Windows PowerShell. On Windows with the NetTCPIP module, query the interface alias directly.

```powershell
Get-NetIPAddress -InterfaceAlias 'lan' -AddressFamily IPv4 |
    Select-Object -ExpandProperty IPAddress
```
