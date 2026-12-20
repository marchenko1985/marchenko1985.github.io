# Generate strongly named JSON test fixtures with a T4 template

I wanted a missing fixture to break compilation instead of failing a test at runtime. My host-specific `Json.tt` enumerated JSON files below the template directory and generated one static string property per file.

```csharp
<#@ template debug="false" hostspecific="true" language="C#" #>
<#@ assembly name="System.Core" #>
<#@ import namespace="System.Linq" #>
<#@ import namespace="System.Text" #>
<#@ import namespace="System.Collections.Generic" #>
<#@ import namespace="System.IO" #>
<#@ output extension=".cs" #>
namespace Tests.Fakes
{
    public static class Json
    {
<# foreach(var file in Directory.GetFiles(Host.ResolvePath(""), "*.json", SearchOption.AllDirectories)) { #>
        /// <summary>
        /// <#= file.Replace(Host.ResolvePath(""), "").Trim('\\') #>
        /// </summary>
        public static string <#= Path.GetFileNameWithoutExtension(file) #>
        {
            get
            {
                return @"<#= File.ReadAllText(file).Replace("\"", "\"\"") #>";
            }
        }
<# } #>
    }
}
```

The template doubles quotation marks for a verbatim C# string. This is what it generates for one file.

```csharp
namespace Tests.Fakes
{
    public static class Json
    {
        /// <summary>
        /// Json\FakeResponse.json
        /// </summary>
        public static string FakeResponse
        {
            get
            {
                return @"{""foo"": ""bar""}";
            }
        }
    }
}
```

```csharp
[TestMethod]
public void TestResponseMappingStarterKit()
{
    var fakeResponse = Fakes.Json.FakeResponse;
    //...
}
```

Regenerate after adding, renaming or removing files. Otherwise the old embedded values can survive. Each basename must be a valid, unique C# identifier even across subdirectories. This approach embeds the full fixture in the test assembly, so use small synthetic examples.
