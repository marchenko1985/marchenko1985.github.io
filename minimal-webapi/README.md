# Add ASP.NET Web API 2 to a Web Forms application

I installed `Microsoft.AspNet.WebApi`, `Unity` and `Unity.WebAPI`. In `Global.asax.cs` register the dependency resolver, JSON naming policy and conventional route together during startup. The application supplies `IGreeter` and `Greeter`.

```csharp
using Core;
using Microsoft.Practices.Unity;
using Newtonsoft.Json.Serialization;
using System;
using System.Linq;
using System.Net.Http.Formatting;
using System.Web;
using System.Web.Http;
using Unity.WebApi;

namespace WebForms
{
 public class Global : HttpApplication
 {
  protected void Application_Start(object sender, EventArgs e)
  {
   // Dependency injection
   GlobalConfiguration.Configure(config =>
   {
    var container = new UnityContainer();

    container.RegisterInstance<IGreeter>(new Greeter());

    //container.RegisterType<IGreeter, Greeter>();

    config.DependencyResolver = new UnityDependencyResolver(container);
    var jsonFormatter = config.Formatters.OfType<JsonMediaTypeFormatter>().First();

    jsonFormatter.SerializerSettings.ContractResolver = new CamelCasePropertyNamesContractResolver();

    config.Routes.MapHttpRoute("DefaultApi", "api/{controller}/{id}", new { id = RouteParameter.Optional });
   });
  }
 }
}
```

This uses the classic System.Web pipeline. Requests to `/api/hello/1` resolve to `HelloController` with an optional `id`.
