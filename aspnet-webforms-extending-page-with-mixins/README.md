# Share a headline between controls on one ASP.NET Web Forms page

I wanted any user control to call `Page.SetHeadline`. My first extension class stored the string in a static field. That let unrelated requests overwrite each other’s headline.

Keep only the lookup key static. `Page.Items` supplies storage scoped to the current page.

```csharp
using System.Web.UI;

public static class HeadlinedPage
{
    private static readonly object HeadlineKey = new object();

    public static string GetHeadline(this Page page)
    {
        return page.Items[HeadlineKey] as string ?? string.Empty;
    }

    public static void SetHeadline(this Page page, string value)
    {
        page.Items[HeadlineKey] = value;
    }
}
```

Set the value before the page reads it, for example during control loading before the page’s PreRender event. The extension methods add call syntax. They don’t persist state across postbacks.
