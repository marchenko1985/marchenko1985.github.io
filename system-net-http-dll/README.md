# Resolve conflicting System.Net.Http assembly references in .NET Framework

In my solution one project referenced the framework copy directly while others pulled in a package. I removed the conflicting reference and aligned the projects. This was the redirect in the host application configuration.

```xml
<dependentAssembly>
  <assemblyIdentity name="System.Net.Http" publicKeyToken="b03f5f7f11d50a3a" culture="neutral" />
  <bindingRedirect oldVersion="0.0.0.0-4.2.0.0" newVersion="4.1.1.2" />
</dependentAssembly>
```

The target `4.1.1.2` is an assembly version. Verify the actual deployed DLL with `[Reflection.AssemblyName]::GetAssemblyName($path).Version`. This historical redirect also maps newer versions down, which can cause missing methods. Rebuild and check the loaded version before reusing it.
