# Populate an offline NuGet feed and find missing dependencies

I tried two routines. Staying offline forced me to fetch a package before adding a reference. Switching modes was more convenient, but I had to run `nucache sync` and scan each project while still online. A clean offline restore was the only reliable check. One missing reference pack was `Microsoft.NETCore.App.Ref`.

## NuCache v2

The [PowerShell script linked in the first note](../nuget-without-internet/README.md) uses three directories under `~/.nuget/nucache`. Put the executable in `bin/nucache`, add `bin` to PATH and make the script executable on Unix. `http` stores API metadata and `packages` holds the local feed.

```bash
mkdir -p ~/.nuget/nucache/bin
mkdir -p ~/.nuget/nucache/http
mkdir -p ~/.nuget/nucache/packages
```

| Command | Purpose |
| --- | --- |
| `nucache status` | Check the selected source |
| `nucache sync` | Inspect packages under `~/.nuget/packages` |
| `nucache /path/to/project` | Scan project references |
| `nucache Newtonsoft.Json` | Fetch the latest version and walk dependencies |
| `nucache Newtonsoft.Json 12.0.3` | Request an exact version |
| `nucache offline` and `nucache online` | Remove one source and add the other |

Record `dotnet nuget list source` before changing modes. Those commands assume source names and can affect other projects. The [isolated restore](../nuget-without-internet/README.md) avoids clearing global caches. If a restore fails, capture the exact missing ID and version, fetch it online, then repeat with another empty package directory.

## Why the first version missed packages

I started with direct downloads. The [NuGet service index](https://api.nuget.org/v3/index.json) advertises `PackageBaseAddress` for package files and `RegistrationsBaseUrl` for metadata. Discover the endpoints instead of hard-coding `v3-flatcontainer`. A registration may point to separate pages. Follow them to the dependency groups.

The first script took a version range’s lower endpoint. That fails for exclusive bounds, floating versions and framework-specific groups. Reading XML alone also misses evaluated MSBuild properties. Let NuGet resolve the graph and use the script as a way to prefill the feed.

## What the scan showed

The sample covered 667 projects and 1,302 packages. Newtonsoft.Json appeared 123 times, Dapper 84 and AutoMapper 72. I counted 37 references to Dapper 2.0.123. One internal events package had 20 different version expressions, including 24 references to `1.*` and 14 to `1.4.*`. NEST and AWSSDK.S3 each had 18 expressions. These are declared constraints. Multiple expressions may resolve to the same version. That distinction matters when estimating how many package files to download.
