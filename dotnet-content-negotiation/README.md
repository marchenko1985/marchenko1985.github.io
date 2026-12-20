# Negotiate JSON or XML and link an XSLT stylesheet in ASP.NET Core 2.1

The same posts action could return JSON for an API client and XML for a browser. Adding an XML formatter made XML available. Setting `RespectBrowserAcceptHeader = true` also let MVC consider browser headers containing a wildcard. Use explicit requests to isolate formatter selection.

```bash
curl -i -H 'Accept: application/json' http://localhost:5000/posts
curl -i -H 'Accept: text/xml' http://localhost:5000/posts
```

In [Program.cs](Program.cs), `MyXmlSerializerOutputFormatter.Serialize` writes this instruction before calling the base serializer.

```xml
<?xml-stylesheet type="text/xsl" href="template.xsl"?>
```

Serve [template.xsl](template.xsl.txt) as `template.xsl` from `wwwroot` with static files enabled. The client has to support XSLT for this presentation to work. The sample adds the same instruction to every XML result, so scope it to posts if other actions return unrelated types.

![Posts rendered from XML with XSLT, step 1](dotnet_content_negotiation_xslt.png)
