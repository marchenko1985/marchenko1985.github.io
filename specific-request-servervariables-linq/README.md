# Compare selected IIS request variables with LINQ

I needed to compare paths before and after URL rewriting in a Web Forms diagnostic grid. Substring matching on `URL` collected unrelated keys. Enumerate the requested names directly and skip missing values.

```csharp
var keys = new String[] {
  "CACHE_URL",
  "DOCUMENT_ROOT",
  "HTTP_URL",
  "HTTP_HOST",
  "PATH_INFO",
  "PATH_TRANSLATED",
  "QUERY_STRING",
  "REQUEST_FILENAME",
  "REQUEST_URI",
  "SCRIPT_FILENAME",
  "SCRIPT_NAME",
  "SCRIPT_TRANSLATED",
  "UNENCODED_URL",
  "URL",
  "URL_PATH_INFO",
  "APP_POOL_ID",
  "APPL_MD_PATH",
  "APPL_PHYSICAL_PATH",
  "GATEWAY_INTERFACE",
  "SERVER_SOFTWARE",
  "SSI_EXEC_DISABLED"
};

grd.DataSource = from key in keys
                 from value in Request.ServerVariables.GetValues(key) ?? Array.Empty<string>()
                 select new { key, value };
grd.DataBind();
```

Keep the grid private and HTML-encode values. Query strings can contain tokens and physical paths reveal deployment details.
