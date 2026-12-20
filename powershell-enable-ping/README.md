# Allow inbound IPv4 ping from the local subnet on a private Windows network

The built-in Echo Request rule can have a localized display name. Check existing ICMP rules before creating a narrow inbound rule in an elevated session.

```powershell
Get-NetFirewallPortFilter -Protocol ICMPv4 | Get-NetFirewallRule
New-NetFirewallRule -Name AllowLocalPing -DisplayName 'Local IPv4 echo' `
    -Direction Inbound -Action Allow -Protocol ICMPv4 -IcmpType 8 `
    -Profile Private -RemoteAddress LocalSubnet
```

Type 8 is an IPv4 echo request. Check `Get-NetConnectionProfile` if the rule appears to have no effect.
