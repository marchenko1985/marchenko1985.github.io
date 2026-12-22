# Map tuples, underscored columns and comma-separated IDs with Dapper

For a single row with two columns I used a value tuple. Dapper maps tuple elements by position, so keep the projection order explicit.

```csharp
var val = connection.QuerySingle<(int id, string name)>("select 42, 'Fred'");

Assert.Equal(42, val.id);
Assert.Equal("Fred", val.name);
```

For a conventional model, `DefaultTypeMap.MatchNamesWithUnderscores = true` lets `person_id` bind to `PersonId`. Set it once at startup. For unrelated names such as `Bar` and `Foo`, `SELECT Bar AS Foo` works without the custom `ColumnMapping` attribute used in my prototype.

## A stored procedure expecting one string

The procedure expected `1,2` in a single parameter. Dapper also supports expanding lists for `IN` clauses. Here the simplest way to make the intended wire format unambiguous is to convert the integers at the call site.

```csharp
var ids = new[] { 1, 2 };
var rows = connection.Query<MyOutput>(
    "dbo.GetPeople",
    new { Ids = string.Join(",", ids) },
    commandType: CommandType.StoredProcedure);
```

For repeated conversions I experimented with registering `SqlMapper.AddTypeHandler(NumericListTypeHandler.Default)`. This affects other uses of the same type, so check the behavior of list parameters with the installed version.

```csharp
// https://medium.com/dapper-net/custom-type-handling-4b447b97c620
// SqlMapper.AddTypeHandler(NumericListTypeHandler.Default); // <- add me to Startup
public class NumericListTypeHandler : SqlMapper.TypeHandler<List<int>>
{
    public static readonly NumericListTypeHandler Default = new NumericListTypeHandler();

    public override List<int> Parse(object value)
    {
        if (value == null || value == DBNull.Value || string.IsNullOrWhiteSpace((string)value))
            return new List<int>();
        return ((string)value).Split(',').Select(item => int.Parse(item.Trim())).ToList();
    }

    public override void SetValue(IDbDataParameter parameter, List<int> value)
    {
        parameter.Value = string.Join(",", value);
    }
}
```

The original parser attempted `int.Parse("")` for an empty value. Decide whether empty and null mean the same thing before adopting that mapping. XML parameter handling was an open question. See Dapper’s [tuple tests](https://github.com/DapperLib/Dapper/blob/main/tests/Dapper.Tests/TupleTests.cs) and [XML tests](https://github.com/DapperLib/Dapper/blob/main/tests/Dapper.Tests/XmlTests.cs).

## Give one column its own mapping

In November 2022 I tried storing a player's roles in one SQLite text column. Registering a handler for a common collection type affects unrelated queries too. A dedicated Roles type lets other lists keep their usual behavior, including list expansion in an IN clause.

The old demo registered the handler after the insert, so that insert could not demonstrate the handler's write path. In this reconstruction I register it before either query and wrap the array in a record. In a .NET 10 console project add Dapper and Microsoft.Data.Sqlite and replace Program.cs with this example.

```csharp
using System.Data;
using Dapper;
using Microsoft.Data.Sqlite;

SqlMapper.AddTypeHandler(new RolesHandler());
using var db = new SqliteConnection("Data Source=:memory:");
db.Open();
db.Execute("CREATE TABLE Players (Roles TEXT NOT NULL)");
db.Execute("INSERT INTO Players VALUES (@Roles)",
    new { Roles = new Roles(["reader", "editor"]) });

Console.WriteLine(db.QuerySingle<string>("SELECT Roles FROM Players"));
var player = db.QuerySingle<Player>("SELECT Roles FROM Players");
Console.WriteLine(player.Roles.Values.Length);

record Player(Roles Roles);
record Roles(string[] Values);

class RolesHandler : SqlMapper.TypeHandler<Roles>
{
    public override void SetValue(IDbDataParameter parameter, Roles? roles)
    {
        ArgumentNullException.ThrowIfNull(roles);
        if (roles.Values.Any(r => string.IsNullOrWhiteSpace(r) || r.Contains(',')))
            throw new ArgumentException("Expected nonblank roles without commas");
        parameter.DbType = DbType.String;
        parameter.Value = string.Join(",", roles.Values);
    }

    public override Roles Parse(object value) =>
        new((string)value == "" ? [] : ((string)value).Split(','));
}
```

With Dapper 2.1.100 and Microsoft.Data.Sqlite 11.0.1 the first query printed `reader,editor` and the second printed `2`. Reading the raw string first makes it easy to tell which direction failed. An empty list maps to an empty string. The column disallows SQL NULL and the writer rejects blank roles and embedded commas. If a role can contain a comma, use a different encoding. If queries need to filter by role, a separate table is usually simpler.
