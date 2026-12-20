# windows server core - survival guide

https://www.mssqltips.com/sqlservertip/2642/installing-sql-server-2012-on-windows-server-core-part-1/

## Basic server configuration

`sconfig` - perform basic server configuration like changin computer name, deal with network ip addresses, setup updates etc.

## Languages

List installed languages

```ps1
Get-WinUserLanguageList
```

Set languages to english only

```ps1
Set-WinUserLanguageList -LanguageList en-US -Force
```

> Notice: before removing unwanted keyboard languages make sure that your password is not in that langugage

## Region and Date Time

```
c:\windows\system32\intl.cpl
```

## Set new password

```bash
net user administrator P@ssword
```

optionally you may need to activate user if running container:

```bash
net user administrator /active:yes
```

Adding new admin account

```bash
net user /add mac P@ssword
net localgroup administrators mac /add
```

## Rename network adapters

List available network adapters

```ps1
Get-NetAdapter
```

Determine required interface index

```ps1
Get-NetIPAddress -AddressFamily IPv4 | Select-Object InterfaceIndex, IPAddress, PrefixOrigin
```

```ps1
Rename-NetAdapter -Name 'Ethernet' -NewName 'LAN'
Rename-NetAdapter -Name 'Ethernet 2' -NewName 'WAN'
```

## Add domain user to local administrators group

```bash
net localgroup Administrators /add RABOTA\AlexandrM
```

## Disable IPv6

```ps1
Disable-NetAdapterBinding -InterfaceAlias Ethernet -ComponentID ms_tcpip6
```

## Set PATH

```bash
SETX /M PATH "%PATH%;C:\your path with spaces"
```

> `/M` - adds path to machine, without it user path will be modified

## Cleanup and analyze disk

```bash
Dism.exe /online /Cleanup-Image /AnalyzeComponentStore
Dism.exe /online /Cleanup-Image /StartComponentCleanup /ResetBase
```

## Get disk space

```ps1
$c = get-wmiobject Win32_LogicalDisk |? DeviceID -EQ 'C:'
($c.Size - $c.FreeSpace) / 1Gb
```

## Measure disk speed

```bash
winsat disk -drive c
```

## Optimize VHD (reduce vhdx file size)

Turn off VM

Attach VHD to your host machine

run sdelete (https://technet.microsoft.com/en-us/sysinternals/sdelete.aspx)

```bash
sdelete -s -z e:
```

Defragment drive

In drive management shrink disk as much as possible

```ps1
Get-VM | Get-VMHardDiskDrive | Optimize-VHD -Mode Full
```

## Firewall

### Allow certain port

```ps1
New-NetFirewallRule -DisplayName "Postgres" -Direction Inbound -Protocol TCP -LocalPort 5432 -Action Allow
```

### Allow RDP

```ps1
Enable-NetFirewallRule -DisplayGroup “Remote Desktop”
```

### Allow ICMP

```bash
netsh firewall set icmpsetting 8
```

### Turnoff Firewall

```ps1
Get-NetFirewallProfile | Set-NetFirewallProfile -enabled false
```

## Environment Variables

```ps1
[Environment]::SetEnvironmentVariable('JAVA_HOME', 'C:\jre', 'MACHINE')

$old_path = [Environment]::GetEnvironmentVariable('PATH', 'MACHINE')

[Environment]::SetEnvironmentVariable('PATH', "$old_path;C:\jre\bin", 'MACHINE')
```

## Software

### JRE

```ps1
# Command line installation options: http://docs.oracle.com/javase/8/docs/technotes/guides/install/config.html

# Download link can be found here (look for Windows Offline 64-bit): http://www.java.com/en/download/manual.jsp

cd ~/Downloads

Invoke-WebRequest 'http://javadl.oracle.com/webapps/download/AutoDL?BundleId=207231' -OutFile jre-8u77-windows-x64.exe

.\jre-8u77-windows-x64.exe INSTALL_SILENT=Enable STATIC=Enable AUTO_UPDATE=Disable NOSTARTMENU=Enable

$jre = Get-ChildItem 'C:\Program Files\Java' | Sort-Object Name | Select-Object -ExpandProperty Name -First 1

$java_home = "C:\Program Files\Java\$jre"

$java_bin = "$java_home\bin"

$old_path = [Environment]::GetEnvironmentVariable('PATH', 'MACHINE')

[Environment]::SetEnvironmentVariable('JAVA_HOME', $java_home, 'MACHINE')

[Environment]::SetEnvironmentVariable('PATH', "$old_path;$java_bin", 'MACHINE')

Restart-Computer -Force

java -version
```
