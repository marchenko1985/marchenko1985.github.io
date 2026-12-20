# Powershell enable ping

List Firewall rules:

```ps1
Get-NetFirewallRule | select DisplayName
```

Enable ping:

```ps1
Set-NetFirewallRule -DisplayName "File and Printer Sharing (Echo Request - ICMPv4-In)" -enabled True
```

If there is no rule, you can create one like this:

```ps1
New-NetFirewallRule -Name Allow\_Ping -DisplayName "Allow Ping"  -Description "Packet Internet Groper ICMPv4" \-Protocol ICMPv4 -IcmpType 8 -Enabled True -Profile Any -Action Allow
```
