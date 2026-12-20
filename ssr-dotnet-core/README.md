# Render HTML in Node from an ASP.NET Core MVC view

The 2017 SpaServices tag helper called Node on the server and inserted the result into the MVC response. Returning the request path and time made it easy to tell where the HTML came from. This uses the archived [JavaScriptServices](https://github.com/aspnet/JavaScriptServices) stack.

```bash
mkdir acme
cd acme
dotnet new mvc
dotnet add package Microsoft.AspNetCore.SpaServices
npm init -y -f
npm i -S aspnet-prerendering
```

Register the helper in `Views/_ViewImports.cshtml`.

```razor
@addTagHelper *, Microsoft.AspNetCore.SpaServices
```

In `Startup.cs` put the fallback after the ordinary MVC route.

```csharp
app.UseMvc(routes =>
{
    routes.MapRoute(
        name: "default",
        template: "{controller=Home}/{action=Index}/{id?}");

    routes.MapSpaFallbackRoute(
        name: "spa-fallback",
        defaults: new { controller = "Home", action = "Index" });
});
```

In `Views/Home/Index.cshtml` point the helper at `src/boot.js`.

```razor
<div id="app" asp-prerender-module="src/boot"></div>
```

In that module escape request values before inserting them into HTML text.

```js
const prerendering = require('aspnet-prerendering')

const escapeText = s => String(s).replace(/&/g, '&amp;')
  .replace(/</g, '&lt;').replace(/>/g, '&gt;')

module.exports = prerendering.createServerRenderer((params) => {
  return new Promise((resolve, reject) => {
    const result = `
            <h1>Hello from JS</h1>
            <p>Current time in Node is: ${new Date()}</p>
            <p>Request path is: ${escapeText(params.location.path)}</p>
            <p>Absolute URL is: ${escapeText(params.absoluteUrl)}</p>
        `
    resolve({ html: result })
  })
})
```

In my test the .NET host ran roughly three times as fast as the Node host and appeared more stable under load. The archive lacks the benchmark setup, so I would repeat the measurement before choosing a renderer.
