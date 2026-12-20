# Wire up Swagger, CORS and validation in an ASP.NET Core 2.x API

My starting point was the [MVC Boilerplate templates](https://github.com/ASP-NET-MVC-Boilerplate/Templates). For an API the root redirected to Swagger and a separate frontend needed access from its own origin.

Register the policy once in `ConfigureServices`. Only add `AllowCredentials()` when the client needs cookies or other browser credentials, and keep the origin explicit.

```csharp
services.AddCors(options => options.AddPolicy("frontend", policy =>
    policy.WithOrigins("https://app.example.org")
          .AllowAnyMethod().AllowAnyHeader()));
```

The MVC setup kept validation error keys consistent with the JSON naming policy.

```csharp
services.AddSwaggerGen(c => c.SwaggerDoc("v1", new Info { Title = "Example", Version = "v1" }));
services.AddMvc(options => options.Filters.Add(new ValidateModelAttribute())).AddJsonOptions(x =>
{
  x.SerializerSettings.ContractResolver = new DefaultContractResolver
  {
    NamingStrategy = new CamelCaseNamingStrategy
    {
      ProcessDictionaryKeys = true
    }
  };
});
```

In the old `Configure` pipeline, handle CORS before MVC and serve the document at the URL expected by the UI.

```csharp

app.UseCors("frontend");
app.UseRewriter(new RewriteOptions().AddRedirect("^$", "swagger"));
app.UseSwagger();
app.UseSwaggerUI(c => c.SwaggerEndpoint("/swagger/v1/swagger.json", "v1"));
app.UseMvc();
```

My `ValidateModel` action filter returned a 400 response with errors keyed by camel-case property names. With `[ApiController]` in 2.1, invalid models already generate a 400. Check the error keys expected by the client before dropping the custom response.
