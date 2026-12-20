# Run ASP.NET Web Forms on a Windows node in Kubernetes

I added a Windows node pool and ran a .NET Framework 4.8 Web Forms application in IIS. The key constraint was compatibility between Windows Server Core LTSC 2019 and the node OS. The [deployment](kube.yml) schedules the container on Windows.

```dockerfile
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8 as build
WORKDIR /code

COPY App.sln .
COPY App/App.csproj App/App.csproj
COPY App/packages.config App/packages.config
COPY Lib/Lib.csproj Lib/Lib.csproj
COPY Lib/packages.config Lib/packages.config
RUN nuget restore App.sln

COPY . .
RUN msbuild App/App.csproj /p:PublishUrl=publish /p:DeployOnBuild=true /p:Configuration=Release /p:WebPublishMethod=FileSystem /p:DeployTarget=WebPublish


FROM mcr.microsoft.com/dotnet/framework/aspnet:4.8-windowsservercore-ltsc2019

# Optional: will forward logs to stdout, so we can use kubectl logs to see whats going on
WORKDIR /LogMonitor
ADD https://github.com/microsoft/windows-container-tools/releases/download/v1.2/LogMonitor.exe .
COPY LogMonitorConfig.json .

WORKDIR /
COPY entrypoint.ps1 .

WORKDIR /inetpub/wwwroot
COPY --from=build /code/App/publish .

ENTRYPOINT ["/LogMonitor/LogMonitor.exe", "powershell.exe", "-f", "/entrypoint.ps1"]
```

The [PowerShell entrypoint](entrypoint.ps1) overrides existing `appSettings` by key and connection strings by name, removes the compilation debug attribute and optionally sets the forms cookie name and domain. It saves the root Web.config before starting `ServiceMonitor.exe w3svc`. The revision targets the site root explicitly and avoids logging configuration values. Check the assumed XML sections and use a domain you control.

I built on a Windows GitHub Actions runner. Check the runner image and base image versions before repeating it. The Dockerfile assumes the original solution, publish profile and `LogMonitorConfig.json`, which are absent here. LogMonitor forwarded selected logs to stdout for `kubectl logs`. For node metrics see [Windows exporter](../../../2022/10/windows-exporter/README.md).
