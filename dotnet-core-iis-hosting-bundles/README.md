# Check .NET Core hosting bundle registrations on an IIS server

On the 64-bit Windows server I checked, the installer recorded .NET Core updates under the 32-bit registry view. Run this from 64-bit PowerShell.

```powershell
$path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Updates\.NET Core'
if (Test-Path $path) { (Get-Item $path).GetSubKeyNames() }
```

A missing key is inconclusive on newer installations. `dotnet --list-runtimes` shows installed runtimes separately. For IIS also check that the ASP.NET Core Module is registered.
