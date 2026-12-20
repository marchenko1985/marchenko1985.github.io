# List SQL Server stored procedure parameters in ASP.NET

`SqlCommandBuilder.DeriveParameters` populates the parameter collection from server metadata without running the procedure. Use a fresh command because this extra round trip replaces any parameters already attached to it.

```csharp
using (var connection = new SqlConnection(Common.ConnectionString))
using (var command = new SqlCommand("dbo.spResumeBaseUse_GetList", connection))
{
    command.CommandType = CommandType.StoredProcedure;
    connection.Open();
    SqlCommandBuilder.DeriveParameters(command);
    Response.Write("<table>");
    foreach (SqlParameter parameter in command.Parameters)
    {
        if (parameter.Direction == ParameterDirection.ReturnValue) continue;
        string name = parameter.ParameterName.TrimStart('@');
        Response.Write(string.Format("<tr><td>{0}</td><td>{1}</td></tr>",
            Server.HtmlEncode(name), parameter.SqlDbType));
    }
    Response.Write("</table>");
}
```

The Web Forms example uses `System.Data` and `System.Data.SqlClient`. Filtering by direction keeps output parameters while excluding the procedure return code. Replace the schema and connection string with the ones used by the application.
