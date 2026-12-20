# Read an XLSX worksheet into a C# DataGridView with ACE OLE DB

The Windows ACE provider exposes worksheets as tables ending in `$`. The first schema row can be a named range, so select a known sheet by name. `HDR=YES` treats its first row as column names.

```csharp
var options = new OleDbConnectionStringBuilder {
    Provider = "Microsoft.ACE.OLEDB.12.0",
    DataSource = @"C:\data\products.xlsx"
};
options["Extended Properties"] = "Excel 12.0 Xml;HDR=YES";
var table = new DataTable();
using (var connection = new OleDbConnection(options.ConnectionString))
using (var adapter = new OleDbDataAdapter("SELECT * FROM [Products$]", connection))
{
    adapter.Fill(table);
}
dataGridView1.DataSource = table;
```

For an unfamiliar workbook, open the connection and inspect `connection.GetOleDbSchemaTable(OleDbSchemaGuid.Tables, null)` for `TABLE_NAME` values. Match the installed ACE provider architecture to the running process.
