# Invalidating one ASP.NET Web Forms output cache entry

Pass the absolute virtual path of the cached page to `HttpResponse.RemoveOutputCacheItem`. Resolve the application-relative path first so the example also works under a virtual directory.

Load `OutputCached.aspx` twice. The timestamp should stay fixed for up to an hour. Click the button on the second page and reload the first. The next request should render a fresh timestamp. This example uses the server cache on a single instance. Restrict access to the invalidation page.

**OutputCached.aspx**

```html
<%@ Page Language="VB"  ContentType="text/html" ResponseEncoding="iso-8859-1" %>
<%@ OutputCache Duration="3600" Location="Server"  VaryByParam="none" %>
<html>
    <head>
        <title>This page is from OutputCache</title>
    </head>
    <body>
        <h1><%=Now()%></h1>
    </body>
</html>
```

**ClearOutputCache.aspx**

```html
<%@ Page Language="VB"  ContentType="text/html" ResponseEncoding="iso-8859-1" %>
<script runat="server">
    Private Sub Button1_Click(ByVal sender As Object, ByVal e As System.EventArgs)
        Dim path As String
        path = VirtualPathUtility.ToAbsolute("~/OutputCached.aspx")
        HttpResponse.RemoveOutputCacheItem(path)
    End Sub
</script>
<html>
    <head>
    </head>
    <body>
        <p>Clear Output Cache</p>
        <form id="Form1" method="post" runat="server">
            <asp:Button id="Button1" OnClick="Button1_Click" runat="server" Text="Clear output cache"></asp:Button>
        </form>
    </body>
</html>
```
