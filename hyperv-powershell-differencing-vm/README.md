# Create a Hyper-V VM from a differencing VHDX with PowerShell

I installed and updated the guest once, shut it down and kept its VHDX as a read-only parent. Each new child stores only its changes. The parent must remain available and unchanged for as long as any child depends on it.

Use a fresh child path and choose the intended virtual switch by name. The VM generation must match the original boot layout.

```powershell
New-VHD -Differencing -Path 'D:\Hyper-V\Virtual Hard Disks\Server1.vhdx' -ParentPath 'D:\Hyper-V\Virtual Hard Disks\Server2016.vhdx'
New-VM -Name Server1 -Generation 2 -VHDPath "D:\Hyper-V\Virtual Hard Disks\Server1.vhdx" -SwitchName 'Lab'
Set-VMMemory -VMName Server1 -DynamicMemoryEnabled $True -StartupBytes 4GB -MinimumBytes 4GB -MaximumBytes 8GB
Set-VMProcessor -VMName Server1 -Count 2
Start-VM -Name Server1
```

My Windows Server 2016 lab guest booted this way. That did not establish that skipping Sysprep is safe for deployed Windows clones. Generalize an image intended for deployment. My Ubuntu test used Generation 1, which has no UEFI Secure Boot setting.

Before cleanup inspect `Get-VMHardDiskDrive -VMName Server1` and `Get-VHD` for the child’s parent path. Removing a VM registration and deleting a virtual disk are separate operations. The original cleanup pipeline could target every attached disk.
