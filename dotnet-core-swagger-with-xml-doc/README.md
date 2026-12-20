# Include C# XML comments in Swashbuckle documentation

There are two steps. The compiler writes XML and Swashbuckle reads it when generating the OpenAPI document. In an SDK-style project let the SDK choose the assembly-based filename.

```xml
<PropertyGroup>
  <GenerateDocumentationFile>true</GenerateDocumentationFile>
  <NoWarn>$(NoWarn);1591</NoWarn>
</PropertyGroup>
```

Suppressing warning 1591 for undocumented public members is optional. Keep the rest of the project’s warnings. In `Startup.ConfigureServices` add this to the existing Swagger configuration.

```csharp
services.AddSwaggerGen(options =>
{
    var file = typeof(Startup).Assembly.GetName().Name + ".xml";
    options.IncludeXmlComments(Path.Combine(AppContext.BaseDirectory, file));
});
```

Check that the XML file appears beside the assembly after publishing. If the controllers live in another assembly, generate and include that assembly’s file too.
