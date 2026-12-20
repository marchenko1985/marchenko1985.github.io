# Choose an HttpUtility encoder for the output context

For a link such as `/search?q=a+b`, first encode the query value and then encode the completed URL for a double-quoted HTML attribute. Encoding the entire URL as one query value also escapes the separators.

```csharp
var url = "/search?q=" + HttpUtility.UrlEncode(term);
var href = HttpUtility.HtmlAttributeEncode(url);
var label = HttpUtility.HtmlEncode(term);
```

- [HtmlAttributeEncode](https://learn.microsoft.com/dotnet/api/system.web.httputility.htmlattributeencode) assumes double quotes around the attribute.
- [HtmlEncode](https://learn.microsoft.com/dotnet/api/system.web.httputility.htmlencode) handles text between tags.
- [UrlEncode](https://learn.microsoft.com/dotnet/api/system.web.httputility.urlencode) encodes a form or query value. A literal plus becomes `%2b` and a space becomes `+`.
- [JavaScriptStringEncode](https://learn.microsoft.com/dotnet/api/system.web.httputility.javascriptstringencode) escapes a JavaScript string value. Pass `addDoubleQuotes: true` for a quoted literal.

![Comparison of encoded strings, step 1](image2018-12-14_15-7-28.png)
