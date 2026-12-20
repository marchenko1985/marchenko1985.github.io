# Include ASP.NET Core 2.x shared store dependencies in publish output

When a server had an older ASP.NET Core shared store, the published application could be missing assemblies that were available on the build machine. In projects using the ASP.NET Core target manifest, set this in a project property group.

```xml
<PublishWithAspNetCoreTargetManifest>false</PublishWithAspNetCoreTargetManifest>
```

This disables the manifest-based exclusion of package assemblies. A framework-dependent application still needs a compatible .NET runtime, and IIS hosting still needs the ASP.NET Core Module from the Hosting Bundle. Check the publish directory and test on the target server before relying on this historical workaround.
