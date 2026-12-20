using System;
using System.ComponentModel.DataAnnotations;
using System.IO;
using Microsoft.AspNetCore;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http.Internal;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Abstractions;
using Microsoft.AspNetCore.Mvc.ActionConstraints;
using Microsoft.AspNetCore.Routing;
using Microsoft.Extensions.DependencyInjection;
using Newtonsoft.Json;

public static class Program
{
    public static void Main(string[] args) => WebHost.CreateDefaultBuilder(args).UseStartup<Startup>().Build().Run();
}

public class Startup
{
    public void ConfigureServices(IServiceCollection services)
    {
        services.AddMvc().SetCompatibilityVersion(CompatibilityVersion.Version_2_1);
    }

    public void Configure(IApplicationBuilder app, IHostingEnvironment env)
    {
        app.UseMvc();
    }
}

public class Person
{
    public int Id { get; set; }
    public string Name { get; set; }
    public int Age { get; set; }
}

public class PatchPersonName
{
    [Required]
    public string Name { get; set; }
}

public class PatchPersonAge
{
    [Required]
    [Range(1, 99)]
    public int Age { get; set; }
}

public class PatchForAttribute : ActionMethodSelectorAttribute
{
    public Type Type { get; }

    public PatchForAttribute(Type type)
    {
        Type = type;
    }

    public override bool IsValidForRequest(RouteContext routeContext, ActionDescriptor action)
    {
        routeContext.HttpContext.Request.EnableRewind();
        var body = new StreamReader(routeContext.HttpContext.Request.Body).ReadToEnd();
        try
        {
            JsonConvert.DeserializeObject(body, Type, new JsonSerializerSettings { MissingMemberHandling = MissingMemberHandling.Error });
            return true;
        }
        catch (Exception)
        {
            return false;
        }
        finally
        {
            routeContext.HttpContext.Request.Body.Position = 0;
        }
    }
}

[ApiController]
public class DemoController : ControllerBase
{
    // curl -s http://localhost:5000/person/1 | jq
    // {
    //     "id": 1,
    //     "name": "Alex",
    //     "age": 33
    // }
    [HttpGet]
    [Route("person/{id:int:min(1)}")]
    public Person Person(int id) => new Person
    {
        Id = id,
        Name = "Alex",
        Age = 33
    };

    // curl -s -X PATCH -H 'Content-Type: application/json' http://localhost:5000/person/1 -d '{"name": "Maria"}'
    [HttpPatch]
    [Route("person/{id:int:min(1)}")]
    [PatchFor(typeof(PatchPersonName))]
    public object PatchPersonName(int id, [FromBody]PatchPersonName model) => new
    {
        Id = id,
        Kind = "PATCH",
        Prop = "Name",
        Value = model.Name
    };

    // curl -s -X PATCH -H 'Content-Type: application/json' http://localhost:5000/person/1 -d '{"age": 30}' | jq
    // {
    //     "id": 1,
    //     "kind": "PATCH",
    //     "prop": "Age",
    //     "value": 30
    // }
    // # still have working validation
    // curl -s -X PATCH -H 'Content-Type: application/json' http://localhost:5000/person/1 -d '{"age": 30000}' | jq
    // {
    //     "Age": [
    //         "The field Age must be between 1 and 99."
    //     ]
    // }
    [HttpPatch]
    [Route("person/{id:int:min(1)}")]
    [PatchFor(typeof(PatchPersonAge))]
    public object PatchPersonAge(int id, [FromBody]PatchPersonAge model) => new
    {
        Id = id,
        Kind = "PATCH",
        Prop = "Age",
        Value = model.Age
    };
}
