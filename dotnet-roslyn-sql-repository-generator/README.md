# Generate Dapper request and result records from SQL Server metadata

My [earlier generator](../../../2022/09/dotnet-source-generator-sql-embed/README.md) embedded queries as constants. It still let the result record drift when someone edited the SELECT list. SQL Server exposes both sides of the contract.

```sql
EXEC sys.sp_describe_first_result_set
    @tsql = N'SELECT TOP (5) Id, Name FROM dbo.City ORDER BY Id';
EXEC sys.sp_describe_undeclared_parameters
    @tsql = N'SELECT Id, Name FROM dbo.City WHERE Id = @Id';
```

The first call returns column names, types and nullability. Use those to build `GetTopCitiesResponse`. The second infers the parameter type from `City.Id`, so `FindCityByIdRequest` can expose the corresponding `Id`. Dapper binds that record as parameters.

The [Roslyn prototype](Generator.cs) walks SQL files and builds a compilation unit with records, query constants, a repository interface, implementations and DI registration. Compare the [generated example](Generated.cs) with a query file after adding a column. Supply a development connection via `DEMO_SQL` for metadata inspection. The archive contains excerpts and assumes the original schema and working directory.

Keep schema access explicit. Generate against a versioned test database and review the diff before committing. A build that quietly connects to a live database will depend on its permissions and current schema. Temporary tables, dynamic SQL and conflicting first result shapes can defeat inference. Validate the type mapping and run a representative query as well.
