# Check the outgoing IP of a proxied .NET web request

In the original console test I requested JSON from IPinfo and compared the address with a direct request. Place credentials on the proxy object, separate from the destination request.

```csharp
var proxy = new WebProxy("proxy.example.org", 8080);
proxy.Credentials = proxyCredentials;
var request = (HttpWebRequest)WebRequest.Create("https://ipinfo.io/json");
request.Proxy = proxy;
request.Accept = "application/json";
using (var response = request.GetResponse())
using (var reader = new StreamReader(response.GetResponseStream()))
    Console.WriteLine(reader.ReadToEnd());
```

Supply `proxyCredentials` through local configuration. This reports the exit IP visible to the external service. For new code use `HttpClientHandler.Proxy` with `HttpClient`. A 407 response is a proxy authentication challenge.
