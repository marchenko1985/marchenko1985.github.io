# Write an HTML list item with HtmlTextWriterTag.Li

In ASP.NET Web Forms, `System.Web.UI.HtmlTextWriterTag` supplies the tag names. `RenderEndTag` closes the most recent open tag.

```csharp
writer.RenderBeginTag(HtmlTextWriterTag.Li);
writer.WriteEncodedText(label);
writer.RenderEndTag();
```
