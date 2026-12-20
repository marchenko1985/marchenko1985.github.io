# Load XML into a WinForms DataGridView and filter it locally

I combined four lookup lists from an ASP.NET handler so I could search by ID or name and toggle categories without another request. Each row had `id`, `name` and `type`. The types represented regions, parent categories, subcategories and a synonym list called `PZ`.

![WinForms lookup grid with text and category filters](dfp_filter.png)

## Serialize the rows

The original `get_items()` depended on application-specific caches and data access classes. It returned a list of `dfp_list_item` objects with three public properties and a parameterless constructor. Writing directly to the response stream avoids replacing `utf-16` in a `StringWriter` result by hand.

```csharp
context.Response.ContentType = "application/xml";
var serializer = new XmlSerializer(typeof(List<dfp_list_item>));
serializer.Serialize(context.Response.OutputStream, get_items());
```

## Bind the table

On the client I used `DataSet.ReadXml` because `BindingSource.Filter` needs an underlying source that supports filtering. This shorter version takes a stream already downloaded from the trusted handler. It assumes a single flat list.

```csharp
void BindItems(Stream input)
{
    var ds = new DataSet();
    var settings = new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null };
    using (var reader = XmlReader.Create(input, settings))
        ds.ReadXml(reader, XmlReadMode.InferSchema);

    bs.DataSource = ds.Tables.Count == 0 ? null : ds.Tables[0];
    dataGridView2.DataSource = bs;
}
```

## Rebuild the filter on each change

`bs` is the form’s `BindingSource`. The original handler emitted Russian labels. Keep the filter literals identical to those wire values. The search string needs escaping for the DataColumn expression language, including the wildcards `%` and `*`.

```csharp
void ApplyFilter()
{
    var clauses = new List<string>();
    if (!checkBox1.Checked) clauses.Add("type <> 'Регион'");
    if (!checkBox2.Checked) clauses.Add("type <> 'Главная рубрика'");
    if (!checkBox3.Checked) clauses.Add("type <> 'Подрубрика'");
    if (!checkBox4.Checked) clauses.Add("type <> 'PZ'");

    var text = textBox1.Text.Trim().Replace("'", "''");
    text = Regex.Replace(text, @"[\[\]*%]", m => "[" + m.Value + "]");
    if (text.Length > 0)
        clauses.Add("(name LIKE '%" + text + "%' OR Convert(id, 'System.String') LIKE '%" + text + "%')");
    bs.Filter = string.Join(" AND ", clauses.ToArray());
}
```

Use `System.Text.RegularExpressions` for `Regex`. The parentheses keep the ID match subject to the same type exclusions as the name match.
