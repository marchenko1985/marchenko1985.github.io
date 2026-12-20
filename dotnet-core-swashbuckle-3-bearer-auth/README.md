# Send a bearer token from Swagger UI 3 with Swashbuckle

I wanted testers to sign in inside Swagger UI. The standard Authorize dialog worked when they already had a token. A custom login needed access to the initialized UI.

![Swagger UI authorization controls, step 1](swaggerui3bearer.png)

![Swagger UI authorization controls, step 2](swaggerui3authpopup.png)

For Swashbuckle 3 I copied the index template from the installed version and embedded it in the assembly.

```xml
<ItemGroup>
  <None Remove="index.html" />
  <EmbeddedResource Include="index.html" />
</ItemGroup>
```

```csharp
app.UseSwaggerUI(c =>
{
    c.SwaggerEndpoint("/swagger/v1/swagger.json", "My API V1");

    var assembly = GetType().GetTypeInfo().Assembly;
    var ns = assembly.GetName().Name;
    c.IndexStream = () => assembly.GetManifestResourceStream($"{ns}.index.html");
});
```

Alternatively serve the page from `wwwroot` and use absolute paths to the UI assets and API document. Check the generated `/swagger/index.html` when upgrading.

In the Swagger UI options use `onComplete` to attach the sign-in control. After a successful login keep the short-lived access token in memory and restrict the interceptor to the intended API.

```js
requestInterceptor: req => {
  const url = new URL(req.url, location.href)
  if (accessToken && url.origin === location.origin && url.pathname.startsWith('/api/')) {
    req.headers = req.headers || {}
    req.headers.Authorization = 'Bearer ' + accessToken
  }
  return req
}
```

Clear the token on sign-out. The API must still validate the signature, issuer, audience and expiry. The original demo relaxed those checks for local testing.
