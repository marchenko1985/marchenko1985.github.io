# Set the ASP.NET page title and meta description from C#

```csharp
this.Page.Title = "TITLE_HERE";

HtmlHead head = (System.Web.UI.HtmlControls.HtmlHead)Header;
HtmlMeta meta = new HtmlMeta();
meta.Attributes.Add("content", "DESCRIPTION_HERE");
meta.Attributes.Add("name", "description");
head.Controls.Add(meta);
```
