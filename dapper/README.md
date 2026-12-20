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
