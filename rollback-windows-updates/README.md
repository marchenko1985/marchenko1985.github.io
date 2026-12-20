# Identify a Windows hotfix before rolling it back

I used the following inventory commands to investigate a regression. The first two produced reports on the desktop on machines with WMIC installed.

```bat
wmic qfe list brief /format:htable > "%USERPROFILE%\Desktop\hotfix.html"
wmic qfe list brief /format:texttablewsys > "%USERPROFILE%\Desktop\hotfix.txt"
```

```powershell
Get-HotFix | Sort-Object InstalledOn -Descending
```

`Get-HotFix` only covers updates reported through the Quick Fix Engineering provider. Check Windows Update history too. My old batch script selected updates by `LastDeploymentChangeTime`, which describes deployment metadata and can differ from the local installation date.

For an individually confirmed removable update, my 2013 interactive command was `wusa.exe /uninstall /KB:2785220`. That number is historical. Verify the package, recovery options and restart requirements first. I removed the unattended bulk version because it could roll back unrelated security fixes.
