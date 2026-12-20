# Refresh Windows Server 2012 DNS forwarders when Wi-Fi changes

I wanted the local DNS server to forward queries to the resolvers supplied by DHCP on the current network. The order matters. Read the adapter addresses before pointing it at loopback. A duplicate connect event could otherwise make the server forward to itself.

My proposed scheduled tasks used NetworkProfile events 10000 and 10001 under **Applications and Services Logs → Microsoft → Windows → NetworkProfile → Operational**. I also investigated WLAN-AutoConfig events 11010 and 11004. Confirm the adapter and lease state in Event Viewer because a connection event can precede DHCP.

## Connect

This assumes an isolated test server, a trusted network and an adapter named `wifi0`. `Set-DnsServerForwarder` replaces the server-wide list. Check that the upstream addresses are not local interfaces. The guard below handles an empty list and IPv4 loopback.

```powershell
$adapter = 'wifi0'
$upstream = (Get-DnsClientServerAddress -InterfaceAlias $adapter -AddressFamily IPv4).ServerAddresses
if (!$upstream -or ($upstream -like '127.*')) { throw 'Check DHCP resolvers' }
Set-DnsServerForwarder -IPAddress $upstream -ErrorAction Stop
Set-DnsClientServerAddress -InterfaceAlias $adapter -ServerAddresses '127.0.0.1'
```

## Disconnect

```powershell
Set-DnsClientServerAddress -InterfaceAlias 'wifi0' -ResetServerAddresses
```

This resets the adapter only. My earlier script also set a hardcoded public forwarder. Preserve and restore the server’s previous forwarders if other clients depend on them. I never verified the full reconnect cycle across different networks.
