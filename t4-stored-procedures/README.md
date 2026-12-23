# Generate C# calls to SQL Server stored procedures with T4

If I rename a procedure in SQL Server, the C# compiler is perfectly happy with `command.CommandText = "SavePerson"`. In 2015 I tried making that name a member of a generated class. The same trick worked for [JSON test fixtures](/t4-json-fakes/).

## Generate the names

A helper queried the sample database at design time. Here is the query reduced to the part the template needed, with a schema filter added so two procedures with the same name in different schemas don't generate duplicate members.

```sql
SELECT ROUTINE_NAME
FROM INFORMATION_SCHEMA.ROUTINES
WHERE ROUTINE_TYPE = 'PROCEDURE' AND ROUTINE_SCHEMA = 'dbo'
ORDER BY ROUTINE_NAME
```

The original Visual Studio template exposed the first column through a helper called `T4.StoredProcedureNames`. Here is the loop with a fixed input so you can try it without a database. Save it as `StoredProcedureNames.tt` and run the TextTemplatingFileGenerator custom tool.

```text
<#@ template language="C#" #>
<#@ output extension=".cs" #>
public static class StoredProcedureNames
{
<# foreach (var name in new[] { "SavePerson" }) { #>
    public static readonly string <#= name #> = "dbo.<#= name #>";
<# } #>
}
```

Text outside the blocks goes straight into the generated file. The loop runs once per name and the two expressions insert the same name into the C# identifier and SQL string.

```csharp
command.CommandType = CommandType.StoredProcedure;
command.CommandText = StoredProcedureNames.SavePerson;
```

Change the template input to `SaveContact`, regenerate and rebuild. The old call now fails to compile. **Regeneration is the important step.** A stale generated file will keep compiling after the database changes. The tiny loop assumes simple identifiers. A general generator needs to escape literals, handle C# keywords and detect name collisions.

## Generate the call too

A later experiment used SQL Server Management Objects to inspect the parameters of one procedure. It generated a method returning a DataSet, put output arguments before optional inputs, then emitted separate loops for binding inputs, creating output parameters and reading them back after `Fill`.

Here's a shortened reconstruction of the generated method using synthetic names and explicit SQL types. Assume the procedure takes an integer person ID and returns an integer count alongside its result set.

```csharp
public static DataSet GetNotes(SqlConnection connection, int personId, out int total)
{
    using var cmd = new SqlCommand("dbo.GetNotes", connection);
    cmd.CommandType = CommandType.StoredProcedure;
    cmd.Parameters.Add("@PersonId", SqlDbType.Int).Value = personId;
    var count = cmd.Parameters.Add("@Total", SqlDbType.Int);
    count.Direction = ParameterDirection.Output;

    using var adapter = new SqlDataAdapter(cmd);
    var result = new DataSet();
    adapter.Fill(result);
    total = (int)count.Value;
    return result;
}
```

The old template mapped SQL Server `int` to C# `Int64`. That looks harmless until you read an output parameter. A boxed `Int32` cannot be unboxed directly as `Int64`. Use `int` for SQL `int` and `long` for `bigint`. The example assumes a non-null count. Handle `DBNull.Value` explicitly if the procedure can return SQL NULL.

Generating the signature catches some caller mistakes after regeneration. The columns inside the DataSet still need a separate test.
