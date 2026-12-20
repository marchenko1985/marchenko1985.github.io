# Rendering an ASP.NET DataGrid to an HTML string

In a .NET Framework desktop utility, I wanted the HTML for the first table of a `DataSet`. Bind the grid before rendering it, then direct its output to a `StringWriter` instead of an HTTP response.

Reference `System.Web` and import `System.IO` and `System.Text`. This assumes `ds.Tables[0]` exists. Controls that depend on a page lifecycle or server form may need a hosting page.

```csharp
StringBuilder sb = new StringBuilder();
System.Web.UI.HtmlTextWriter tw = new System.Web.UI.HtmlTextWriter(new StringWriter(sb));

System.Web.UI.WebControls.DataGrid htmlTable = new System.Web.UI.WebControls.DataGrid();
htmlTable.DataSource = ds.Tables[0];
htmlTable.DataBind();
htmlTable.RenderControl(tw);

MessageBox.Show(sb.ToString());
```
