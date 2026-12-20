# Include dependencies when publishing a .NET application

```xml
<PublishWithAspNetCoreTargetManifest>false</PublishWithAspNetCoreTargetManifest>
```

in csproj enforces dotnet to take all dependencies, so not depend on what is installed or not on server, otherwise fresh [hosting bundle](https://www.microsoft.com/net/download/thank-you/dotnet-runtime-2.1.0-windows-hosting-bundle-installer) is required
