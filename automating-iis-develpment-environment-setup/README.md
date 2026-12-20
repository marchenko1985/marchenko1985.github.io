# Automate IIS development sites and host bindings with PowerShell

We had several ASP.NET projects and needed a developer to open both a local copy and a teammate’s copy by name. The same site inventory drove IIS bindings and the hosts file. A local hostname pointed at loopback. A developer-specific hostname resolved to that developer’s machine.

## What belonged where

- `config.xml` held the shared list of developers, addresses and projects. Machine-specific PowerShell files supplied checkout and temporary paths.
- `SetupIISComponents.cmd` installed prerequisites. The original scripts used `pkgmgr`, .NET 4 and Web Platform Installer. Those commands belong to the 2012 Windows image.
- `SetupHosts.cmd` generated local and remote entries. The helper tagged its lines with `# IIS` to distinguish them from unrelated entries. Preserve other entries and preview changes before replacing anything.
- `SetupSites.cmd` loaded the user settings and ran one setup script per project. `Check-Site` returned 0 for create, 1 for recreate and 2 for skip. Recreating a site can discard bindings and application settings, so inspect an existing site first.

## One site with two names

This reduced example uses invented names in place of our internal addresses. It assumes an elevated Windows PowerShell session with the IIS management tools, an existing checkout and no conflicting bindings.

```powershell
Import-Module WebAdministration
$site = 'Example'
$root = 'C:\Projects\Example\Web'
if (!(Test-Path -LiteralPath $root -PathType Container)) { throw 'Missing checkout' }
if (!(Test-Path "IIS:\Sites\$site")) {
    New-Website -Name $site -Port 80 -HostHeader 'local.example.test' -PhysicalPath $root
    New-WebBinding -Name $site -IPAddress '*' -Port 80 -HostHeader 'developer.example.test'
}
Get-WebBinding -Name $site
```

With both hostnames resolving to this machine, check that both open the same application. If only one works, compare name resolution with the host headers. This create-only example leaves an existing site untouched, including any missing binding.

We used `New-WebVirtualDirectory` for shared images and storage, and `New-WebApplication` for nested ASP.NET applications. The project script also prepared temporary folders. Grant the pool identity write access only to the folders that need it.

The landing page, non-developer setup, scheduled asset sync and build checks were still ideas when I wrote the scripts.
