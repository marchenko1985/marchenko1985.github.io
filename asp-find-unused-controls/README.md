# Find potentially unused ASP.NET Web Forms controls with PowerShell and NDepend

Our main site had accumulated user controls across pages, master pages and other controls. I wanted a short list of files to investigate before cleaning up the codebase. I could ask two different questions. Which controls does the markup mention? Which compiled controls have callers?

## Precompile the site for NDepend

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

## Find controls that no other file mentions

My PowerShell experiment needed only the source tree. It read the markup once, then searched the other files for each control's filename. Excluding the control itself matters because its own directive often mentions a code-behind file like `Promo.ascx.cs`.

Here's a read-only version. Run it from the site root. I added code-behind and configuration files to catch literal paths and changed the original regex check to a literal search so the dot in `.ascx` only matches a dot.

```powershell
$extensions = '.ascx', '.aspx', '.master', '.cs', '.vb', '.config'
$files = Get-ChildItem -Recurse -File |
    Where-Object { $_.Extension -in $extensions } |
    ForEach-Object {
        [pscustomobject]@{
            Path = $_.FullName
            Name = $_.Name
            Text = [string](Get-Content -LiteralPath $_.FullName -Raw -ErrorAction Stop)
        }
    }

foreach ($control in $files) {
    if ($control.Name -notlike '*.ascx') { continue }
    $found = $false
    foreach ($file in $files) {
        if ($file.Path -eq $control.Path) { continue }
        if ($file.Text.IndexOf($control.Name, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $found = $true
            break
        }
    }
    if (-not $found) { $control.Path }
}
```

Suppose `Default.aspx` registers `News.ascx`, which in turn registers `Headline.ascx`. Neither appears in the report. Now remove the registration from the page. Only News appears. Headline still has a caller, even though the page can no longer reach it. This is where the NDepend graph helps. Follow the chain back to a page, or repeat the scan after removing a confirmed orphan.

A registration alone doesn't prove the page uses the tag. Comments and duplicate filenames can also hide dead controls. Conversely, a path assembled from a theme name at runtime can make a live control appear unused. Check those cases before touching the markup, code-behind or local resources.

## Two variations on the same check

* **Local resources.** My scripts paired files such as `App_LocalResources/News.ascx.uk.resx` with `News.ascx` in the parent directory. For a key like `Title.Text`, check for `meta:resourcekey="Title"` as well as explicit lookups. A search for the full key alone misses implicit localization. Global resources have no single owning page.
* **Angular, 2020.** I walked the TypeScript syntax tree for literal `selector` properties in `@Component` decorators, then searched external HTML templates for the opening tag. The original prefix test also counted `<app-card-list>` as a use of `app-card`. Compare complete tag names instead. Inline templates, routed components and dynamic creation need separate checks.
