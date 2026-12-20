# Keep local IIS sites working when DHCP changes the address

I started by rewriting every website binding in PowerShell after a DHCP change. The useful finding was that my development sites could keep wildcard IP bindings and use distinct hostnames. That removed the need to edit every site.

## Check which layer pins the IP

Run this inventory from Windows PowerShell with the IIS management tools installed.

```powershell
Import-Module WebAdministration
foreach ($site in Get-Website) {
    foreach ($binding in Get-WebBinding -Name $site.Name) {
        [pscustomobject]@{
            Site = $site.Name
            Protocol = $binding.protocol
            Binding = $binding.bindingInformation
        }
    }
}
netsh http show iplisten
```

For example, `*:80:app.test` lets IIS select the site by port and hostname across the addresses HTTP.sys listens on. A binding such as `192.168.1.20:80:app.test` still pins the old address. Use a wildcard only when serving the site on those interfaces is intentional.

In my final experiment the machine had a restricted [HTTP.sys IP listen list](../../02/windows-7-iis-7-5-listen-specific-ip-and-port/README.md). Updating that list was sufficient once the sites used wildcards. An empty list normally needs no update. My old script stopped every site, replaced every IPv4 listener and restarted sites that might have been intentionally offline. Those side effects are why I’ve kept the diagnostic step here.

Also check DNS or the hosts file. A wildcard binding can’t fix a hostname that still resolves to the old IP. I used the [adapter name](../../04/powershell-get-ip-adresses-by-connection-name/README.md) to find the current address and considered a [scheduled event trigger](../windows-shedule-task-on-dhcp-ip-change/README.md).
