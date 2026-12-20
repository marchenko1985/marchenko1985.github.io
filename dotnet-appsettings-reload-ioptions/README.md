# Which .NET options change when a JSON file reloads?

Run the [demo](Program.cs) in a scratch directory. It writes `demo.json` with `Number` set to 42 on startup. Request all four paths once, edit the file while the app is running, then repeat the requests after the file watcher fires.

| Path | Source | After the edit |
| --- | --- | --- |
| `/singleton` | Object bound once | Original value |
| `/options` | `IOptions<Demo>.Value` | Original value |
| `/snapshot` | `IOptionsSnapshot<Demo>.Value` | New value on a new request |
| `/monitor` | `IOptionsMonitor<Demo>.CurrentValue` | New value on the next read |

The file provider uses `reloadOnChange: true`. The harder problem is a singleton built from the settings. Inject the monitor and read `CurrentValue` when needed. Capturing it in the constructor freezes that object. If a change requires rebuilding a connection, plan how in-flight users finish before disposing the old one.

[Options documentation](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/configuration/options) · [Project settings](dependencies.txt)
