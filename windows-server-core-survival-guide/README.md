# Windows Server Core setup and disk maintenance from the command line

I kept these commands for machines without the desktop shell. Start with `sconfig` for computer name, network settings and updates. Keep a console session available while changing networking or remote access.

## Identify the machine and adapters

```powershell
hostname
Get-WinUserLanguageList
Get-Culture
Get-TimeZone
Get-NetAdapter
Get-NetIPAddress -AddressFamily IPv4 |
    Select-Object InterfaceIndex, IPAddress, PrefixOrigin
Get-NetConnectionProfile
```

Match an adapter’s index and IP before renaming it with `Rename-NetAdapter -Name 'Ethernet' -NewName 'LAN'`. Confirm you can still type your login credentials before removing keyboard layouts. For a local password change use the interactive `net user Administrator *` prompt.

## Check access without turning off the firewall

I needed PostgreSQL on TCP 5432, Remote Desktop and ICMP. Check the active profile, existing rules and permitted client subnet separately. For example, `Get-NetTCPConnection -LocalPort 5432 -State Listen` checks for a listener and `Test-NetConnection db01 -Port 5432` tests reachability from a client. A failed ping alone does not tell you whether PostgreSQL is reachable.

## Check storage

```powershell
Get-Volume | Select-Object DriveLetter, SizeRemaining, Size
Dism.exe /Online /Cleanup-Image /AnalyzeComponentStore
winsat disk -drive c
```

WinSAT availability varies by installation. Review the component store report first. Using `/ResetBase` during cleanup prevents uninstalling the superseded updates. I also looked at shrinking dynamically expanding Hyper-V disks. Free space inside the guest does not immediately shrink the VHDX. Back up and shut down the VM, verify the exact disk and checkpoint chain, then use the Hyper-V host’s compaction tools on that disk only.

## Check a Java installation

```powershell
[Environment]::GetEnvironmentVariable('Path', 'Machine')
Get-Command java
java -version
```

After installing a JRE, open a new shell to check the machine PATH. My original `setx` shortcut copied the expanded process PATH into the machine setting and could truncate it. Preserve the existing machine value and add only the intended directory.
