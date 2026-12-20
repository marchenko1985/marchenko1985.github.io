# Avoid circular references when using JavaScriptSerializer

My ASP.NET handler appeared to hang while serializing a company object with links back to other objects. The response only needed a few fields. I projected the public scalar properties into a dictionary to stop the serializer traversing the relationships.

```csharp
using System;
using System.Collections.Generic;
using System.Reflection;
using System.Web.Script.Serialization;

// Inside the handler
string CompanyJson(object company)
{
    var data = new Dictionary<string, object>();
    foreach (var p in company.GetType().GetProperties(BindingFlags.Instance | BindingFlags.Public))
    {
        if (p.GetGetMethod() == null || p.GetIndexParameters().Length != 0) continue;
        if (!p.PropertyType.IsPrimitive && p.PropertyType != typeof(string)) continue;
        data.Add(p.Name, p.GetValue(company, null));
    }
    return new JavaScriptSerializer().Serialize(new { success = true, message = "ok", data });
}
```

This is the .NET Framework serializer. `IsPrimitive` excludes decimals, dates and nullable types. Property getters can still execute code. For a public response, explicitly select the fields the caller may see. Serializing the entire envelope also avoids the invalid single-quoted JSON in my original string concatenation.
