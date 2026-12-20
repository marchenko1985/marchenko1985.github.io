# Supply an Entra bearer token to NEST 7 before each request

I wanted to move an Elasticsearch 7 client from static credentials to workload identity without upgrading the whole application. The NEST version I tried exposed Basic and API key constructors. The useful hook was `OnRequestDataCreated`. I first confirmed it could replace a Basic header, then switched to a bearer token.

```csharp
var scope = "api://elastic-dev/.default";
var credential = new DefaultAzureCredential();
var settings = new ConnectionSettings(new Uri("https://elastic.example.org"));
settings.OnRequestDataCreated(request =>
{
    var context = new TokenRequestContext(new[] { scope });
    var token = credential.GetToken(context);
    request.Headers.Set("Authorization", "Bearer " + token.Token);
});
var client = new ElasticClient(settings);
```

This fragment uses Azure.Identity, Azure.Core and Nest. Substitute the trusted cluster endpoint and its registered scope. The original Cloud ID constructor required placeholder credentials. The URI form avoids sending dummy credentials if the callback fails.

Reuse the credential so the SDK can cache tokens. The hook is synchronous, so a refresh can block. Fail the request if acquisition fails. Check a read-only search and test a denied index. Never log the header. The server must already have a [JWT realm and role mapping](../passwordlress-elastic/README.md).
