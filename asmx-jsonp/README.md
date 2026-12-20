# Call a public ASMX calculator across origins with jQuery JSONP

jQuery replaces `callback=?` with a generated function name. The legacy ASMX method responds with JavaScript that calls that function with `{"c":4}`. JSONP runs in the caller’s page and is suitable only for trusted, public, read-only endpoints. For a new service use JSON with an explicit CORS policy.

## Web.config

```xml
<?xml version="1.0"?>
<configuration>
	<system.web>
		<compilation debug="false" targetFramework="4.0"/>
		<webServices>
			<protocols>
				<!-- Allow GET request for Web Services -->
				<add name="HttpGet" />
			</protocols>
		</webServices>
	</system.web>
</configuration>
```

## Calculator.cs

I restricted the callback to a single identifier and used a serializer. The original reflected the entire parameter into script and labeled it as JSON.

```csharp
using System;
using System.Collections.Generic;
using System.Web;
using System.Web.Script.Services;
using System.Web.Services;

[WebService(Namespace = "http://tempuri.org/")]
[WebServiceBinding(ConformsTo = WsiProfiles.BasicProfile1_1)]
[ScriptService]
public class Calculator : System.Web.Services.WebService {

	// Normal behaviour
	[WebMethod]
	public int Add(int a, int b) {
		return a + b;
	}

	// JSONP
	// Do not forget to add "<add name="HttpGet" />" to Web.config\configuration\webServices\protocols
	// Notice that method returns nothing (void)
	[WebMethod]
	public void JSAdd(int a, int b)
	{
		int original_result = Add(a, b);

        var callback = Context.Request.QueryString["callback"];
        if (!System.Text.RegularExpressions.Regex.IsMatch(callback ?? "", @"\A[A-Za-z_$][A-Za-z0-9_$]*\z")) {
            Context.Response.StatusCode = 400;
            return;
        }
        string json = new System.Web.Script.Serialization.JavaScriptSerializer()
            .Serialize(new { c = original_result });
        Context.Response.ContentType = "application/javascript";
        Context.Response.Write(callback + "(" + json + ");");
    }
}
```

## Client

```js
jQuery.getJSON('http://localhost:54161/Calculator.asmx/JSAdd?a=2&b=2&callback=?', function (data) {
  alert(data.c) // 4
})
```
