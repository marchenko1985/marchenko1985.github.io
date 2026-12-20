# Test a local NuGet feed before losing internet access

Switching branches prompted Rider to restore packages even though I had prepared local database images. A working build on a warm machine hid missing dependencies. My simplest check is to restore from a folder feed into an empty package directory.

Run from the solution directory with the matching SDK installed. Point `feed` at a local folder containing the required `.nupkg` files, including transitive dependencies.

```bash
set -eu
feed="$HOME/.nuget/nucache/packages"
scratch=$(mktemp -d)
dotnet restore --source "$feed" --packages "$scratch/packages" --no-http-cache --force
dotnet build --no-restore
```

Use a disposable checkout and repeat for each branch, target framework and runtime you will need. Test disconnected too. A local package source alone does not supply missing SDKs or workloads. When a lock file is maintained, use locked mode.

## Approaches I tried

The [Go proxy](main.go) recorded online responses and replayed them offline. NuGet metadata can point to other hosts, and cached metadata goes stale. A proxy also risks storing authenticated requests. Keep this historical prototype isolated. [Go dependencies](dependencies.txt)

I ended up saving packages explicitly with [NuCache](nucache.ps1). Its mode switches change the configured package sources. The scoped restore above leaves those settings intact. The [follow-up](../nuget-without-internet-survival-guide/README.md) records how the script populated the feed and where it missed dependencies.
