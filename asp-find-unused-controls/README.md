# Find potentially unused ASP.NET Web Forms controls with NDepend

I couldn’t analyze a Web Site project directly in the version of NDepend I used. Publishing to a folder with precompilation enabled produced assemblies that NDepend could inspect. I adjusted the precompilation settings when circular references prevented the first build.

![Precompiled Web Forms project and NDepend results, step 1](precompile.png)

![Precompiled Web Forms project and NDepend results, step 2](precompile_settings.png)

![Precompiled Web Forms project and NDepend results, step 3](ndepend_webforms_controls_usage.png)

![Precompiled Web Forms project and NDepend results, step 4](ndepend_webforms_controls_hierarchy_preview.png)

## Look for controls without callers

The generated control names contained `ascx`. I excluded `FastObjectFactory` because its references made unused controls look reachable.

```csharp
from t in Application.Types
let p = t.TypesUsingMe.Where(p => p.IsClass && !p.IsGeneratedByCompiler && !p.Name.StartsWith("FastObjectFactory"))
where p.Count() == 0 && t.IsClass && !t.IsGeneratedByCompiler && t.Name.Contains("ascx") && !t.Name.StartsWith("FastObjectFactory")
select new{t,p}
```

Use **Export Query Result to Graph** on this broader query to see controls and pages together.

```csharp
Application.Types.Where(t => t.IsClass && !t.IsGeneratedByCompiler && (t.Name.Contains("ascx") || t.Name.Contains("aspx")) && !t.Name.StartsWith("FastObjectFactory")).Select(t => new {t})
```

## Check methods and fields

```csharp
from m in Application.Methods
where

    m.NbMethodsCallingMe == 0
&& m.ParentAssembly.Name.Contains("ascx")
&& !m.IsGeneratedByCompiler
&& !m.IsConstructor
&& !m.ParentType.Name.Contains("FastObjectFactory")
&& !m.IsExplicitInterfaceImpl
&& !m.IsClassConstructor
&& !m.IsVirtual

//TODO: events?
&& !m.IsEventAdder
&& !m.IsEventRemover

&& !m.ParentType.IsDelegate

&& !m.Name.StartsWithAny("Page_", "zz")

&& !m.IsPropertyGetter
&& !m.IsPropertySetter

select new { m, m.NbMethodsCallingMe }
```

```csharp
from f in Application.Fields
where f.NbMethodsUsingMe == 0 && f.ParentAssembly.Name.Contains("ascx")
select new { f, f.NbMethodsUsingMe }
```

These are review candidates. A control loaded by path with `LoadControl`, reflection or configuration may have no discoverable caller in the compiled graph. Search for the markup path and exercise the affected pages before deleting it.
