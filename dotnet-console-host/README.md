# Run one .NET console task with host logging and dependency injection

The original experiment switched to `Microsoft.NET.Sdk.Web` to get configuration, logging and dependency injection. I set Development in debug builds so Rider and the terminal picked up the same settings. Starting a WebApplication can also open a listening port. A console job can use the Generic Host instead.

```csharp
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

var builder = Host.CreateApplicationBuilder(args);
builder.Services.AddSingleton<Worker>();
using var host = builder.Build();
await host.StartAsync();
try
{
    await host.Services.GetRequiredService<Worker>().Work();
}
finally
{
    await host.StopAsync();
}

class Worker(ILogger<Worker> logger)
{
    public Task Work()
    {
        logger.LogDebug("WORKING");
        return Task.CompletedTask;
    }
}
```

This version uses C# 12 and the Microsoft.Extensions.Hosting package. Set `DOTNET_ENVIRONMENT` explicitly and enable Debug for the worker category to see `WORKING`. Stopping and disposing the host lets hosted services shut down and logging providers flush. `RunAsync` would keep a one-shot job waiting for shutdown.
