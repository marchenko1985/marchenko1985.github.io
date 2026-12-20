# Enable ASP.NET Core HTTP logging without recording authorization headers

I needed to see whether the server received `Accept-Encoding` and returned `Content-Encoding`. Register HTTP logging before building the app and place the middleware before the endpoint.

```csharp
using Microsoft.AspNetCore.HttpLogging;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddHttpLogging(options =>
{
    options.LoggingFields = HttpLoggingFields.RequestMethod |
        HttpLoggingFields.RequestHeaders | HttpLoggingFields.ResponseStatusCode |
        HttpLoggingFields.ResponseHeaders;
    options.RequestHeaders.Add("Accept-Encoding");
    options.ResponseHeaders.Add("Content-Encoding");
});
var app = builder.Build();
app.UseHttpLogging();
app.MapGet("/", () => "Hello World!");
app.Run();
```

In `appsettings.json`, override the middleware category so other Microsoft logs can stay quiet.

```json
{
  "Logging": {
    "LogLevel": {
      "Default": "Information",
      "Microsoft.AspNetCore": "Warning",
      "Microsoft.AspNetCore.HttpLogging": "Information"
    }
  }
}
```

Check for request and response events under `Microsoft.AspNetCore.HttpLogging.HttpLoggingMiddleware`. A header printed as `[Redacted]` reached the middleware. Its value was withheld. Leave credentials and cookies redacted and avoid logging bodies by default. [Project settings](dependencies.txt)
