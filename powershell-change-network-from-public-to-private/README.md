# Change one trusted Windows network profile to Private

My machine had a VirtualBox host-only adapter as well as an Internet connection. Filtering for the first connected adapter could change the wrong firewall profile. Check the alias and substitute the actual index in an elevated session.

```powershell
Get-NetConnectionProfile | Select-Object InterfaceAlias, InterfaceIndex, NetworkCategory
Set-NetConnectionProfile -InterfaceIndex 12 -NetworkCategory Private
Get-NetConnectionProfile -InterfaceIndex 12
```

Use Private only on a trusted network. Windows manages domain-authenticated profiles automatically.
