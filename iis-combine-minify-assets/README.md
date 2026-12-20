# Bundle and minify CSS and JavaScript in ASP.NET Web Forms

I installed the ASP.NET Web Optimization Framework through NuGet. `System.Web.Optimization` provided the bundles, the Web Forms assembly integrated them with the site and WebGrease handled minification. My IIS 7 setup also needed `Microsoft.Web.Infrastructure.dll`.

## Global.asax

```aspx
<%@ Application Language="C#" %>
<%@ Import Namespace="System.Web.Optimization" %>

<script runat="server">
    void Application_Start(object sender, EventArgs e)
    {
        BundleTable.EnableOptimizations = true; // this will override Web.config/configuration/system.web/compilation[@debug=true]

        // Example of adding script bundle
        BundleTable.Bundles.Add(new ScriptBundle("~/bundles/js/all").Include(
            "~/js/a.js",
            "~/js/b.js"));

        // Example of adding styles bundle (can be also done via Bundle.config)
        BundleTable.Bundles.Add(new StyleBundle("~/bundles/css/all").Include(
            "~/css/a.css",
            "~/css/b.css"));
    }
</script>
```

The startup code registers `/bundles/js/all` and `/bundles/css/all`. It forces optimization even when compilation debugging is enabled. Leave out that assignment to follow the debug setting.

## Optional Bundle.config

```xml
<?xml version="1.0" encoding="utf-8" ?>
<bundles version="1.0">
    <!-- Example of styles bundle -->
    <styleBundle path="~/bundles/css/config">
    <include path="~/css/a.css" />
    <include path="~/css/b.css" />
    </styleBundle>
    <!-- Scripts bundles can not be done this way -->
</bundles>
```

This adds the separate `/bundles/css/config` example. Use the bundle URL in the page in place of the constituent files to avoid loading them twice.

## Web.config

```xml
<?xml version="1.0"?>
<configuration>
    <system.web>
    <!-- debug="true" turns off bundles - can be overwritten in Global.asax -->
    <compilation debug="false" targetFramework="4.0"/>
    <httpRuntime targetFramework="4.0"/>
    </system.web>
</configuration>
```
