# Choosing ExecuteReader, ExecuteScalar or ExecuteNonQuery in ASP.NET

In this Web Forms example the return value determines which `SqlCommand` method to use. The connection string named `RabotaUA` comes from `Web.config`. The sample assumes `EventId` is a SQL Server `int`.

```csharp
using (var con = new SqlConnection(
    ConfigurationManager.ConnectionStrings["RabotaUA"].ConnectionString))
using (var cmd = new SqlCommand(
    "SELECT * FROM ChannelEvents WHERE EventId = @EventId", con))
{
    cmd.Parameters.Add("@EventId", SqlDbType.Int).Value = 1;
    con.Open();
    var html = new StringBuilder();
    using (var reader = cmd.ExecuteReader())
    {
        while (reader.Read())
        {
            for (int i = 0; i < reader.FieldCount; i++)
            {
                html.Append(HttpUtility.HtmlEncode(reader[i].ToString()));
                html.Append("<br />");
            }
            html.Append("<hr />");
        }
    }
    return html.ToString();
}
```

`ExecuteReader()` streams rows. The `using` blocks also release the reader and connection if rendering fails. SQL parameters protect the query boundary. HTML encoding protects the separate step of displaying a value in a page.

For one value, use `ExecuteScalar()`. It returns the first column of the first row.

```csharp
using (var count = new SqlCommand("SELECT COUNT(*) FROM users", con))
    return (int)count.ExecuteScalar();
```

For a write such as `DELETE FROM users WHERE userid = @id`, bind the ID and use `ExecuteNonQuery()`. Its return value can be −1 when row counts are suppressed. These alternatives assume an open connection and no active reader.
