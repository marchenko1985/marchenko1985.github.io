# Manage NuGet package sources from the .NET CLI

The .NET Core SDK added source management in 3.1.200. Here `TeamCity` is a local source name. Use the actual feed endpoint in place of the example URL.

```bash
dotnet nuget list source
dotnet nuget add source https://packages.example.org/v3/index.json --name TeamCity
dotnet nuget update source TeamCity --source https://packages.example.org/new/v3/index.json
dotnet nuget remove source TeamCity
```

Add only if the name is absent. Update an existing source in place, and remove it only when retiring the feed. Supply `--configfile` to target one configuration. NuGet’s encrypted password storage is Windows-specific and tied to the same user and machine. Use a credential provider for private feeds.
