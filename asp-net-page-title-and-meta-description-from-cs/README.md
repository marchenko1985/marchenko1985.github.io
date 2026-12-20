# Setting a Web Forms page title and meta description in C#

The page or its master page needs a server-side `<head runat="server">`. In ASP.NET 4 and later, set both properties during page load.

```csharp
Page.Title = "Article title";
Page.MetaDescription = "A short description of the article.";
```

On older Web Forms versions, add the description to `Page.Header` yourself. Use one approach per page to avoid duplicate tags.

```csharp
Page.Title = "Article title";
Page.Header.Controls.Add(new System.Web.UI.HtmlControls.HtmlMeta {
    Name = "description",
    Content = "A short description of the article."
});
```
