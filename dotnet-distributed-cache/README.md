# Synchronize local .NET caches through a headless Kubernetes Service

Could reads stay local even when a shared cache was unavailable? In this .NET 6 experiment each pod kept its own dictionary. A write queued a notification and released a semaphore. A background worker resolved `NOCACHE_SYNC_HOST` and posted the change to each peer except `MY_POD_IP`.

```dockerfile
FROM mcr.microsoft.com/dotnet/sdk:6.0 as build
WORKDIR /app

COPY *.csproj .
RUN dotnet restore

COPY . .
RUN dotnet publish -c Release -o publish


FROM mcr.microsoft.com/dotnet/aspnet:6.0
WORKDIR /app
RUN apt update && apt install -y netcat dnsutils curl iputils-ping
COPY --from=build /app/publish .
EXPOSE 80
ENV ASPNETCORE_ENVIRONMENT=Production
ENTRYPOINT [ "dotnet", "DistributedCache.dll"]
```

The [manifest](kube.yml) points the worker at `nocacheheadless`. With `clusterIP: None`, DNS returns endpoint addresses so one update can reach multiple replicas. In [Program.cs](Program.cs), `/sync/players` calls `Sync` to update local state without broadcasting it again. Entries default to ten minutes with a cleanup pass every minute.

This buys local reads at the cost of fan-out on every write. A newly started pod has no history. Missed or reordered messages can leave pods disagreeing. The dictionary also needs concurrency protection and the sync endpoint needs access controls. The `IDistributedCache` abstraction alone makes none of those guarantees. [Project settings](dependencies.txt)
