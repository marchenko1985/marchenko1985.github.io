# Embed SQL files as C# constants with a Roslyn source generator

The SQLite example uses [Insert.sql](Demo/Queries/Insert.sql) and [SelectAllPlayers.sql](Demo/Queries/SelectAllPlayers.sql) alongside the table definition.

I wanted SQL editor support without copying queries into strings or shipping loose files beside the executable. In the .NET 6 demo I registered [Generator.cs](Generator.cs) as an analyzer and passed the SQL files to the compiler.

```xml
<Project Sdk="Microsoft.NET.Sdk">

  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net6.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
    <LangVersion>default</LangVersion>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="Dapper" Version="2.0.123" />
    <PackageReference Include="Microsoft.Data.Sqlite" Version="6.0.8" />
  </ItemGroup>

  <ItemGroup>
    <!-- note OutputItemType="Analyzer" ReferenceOutputAssembly="false" that is required for source generators to work -->
    <ProjectReference Include="..\SqlConstants\SqlConstants.csproj" OutputItemType="Analyzer" ReferenceOutputAssembly="false" />
  </ItemGroup>

  <ItemGroup>
    <!-- note that we are going to catch all sql files -->
    <AdditionalFiles Include="**/*.sql" />
  </ItemGroup>
</Project>
```

The generator walks `context.AdditionalFiles`, takes each filename without its extension as a member name and doubles embedded quotes for a C# verbatim string. `AddSource` contributes `Sql.g.cs` to the compilation. For example, [CreateTable.sql](Demo/CreateTable.sql) becomes `Demo.Sql.CreateTable`.

```csharp
using Dapper;
using Demo;
using Microsoft.Data.Sqlite;

var connection = new SqliteConnection("Data Source=:memory:");
await connection.OpenAsync();

await connection.ExecuteAsync(Sql.CreateTable);
await connection.ExecuteAsync(Sql.Insert);

foreach (var player in connection.Query<Player>(Sql.SelectAllPlayers))
{
  Console.WriteLine(player);
}

public record Player
{
  public int Id { get; init; }
  public string Name { get; init; } = null!;
  public int Age { get; init; }
}
```

![Generated SQL constants in the IDE](gen.png)

The filenames have to be valid C# identifiers and unique across subdirectories. A query edit requires a rebuild. Compilation checks constant names, while SQL syntax and parameter binding still need database tests. Keep runtime values as parameters. An idea to enforce `NOLOCK` globally would also change isolation and allow dirty reads on SQL Server.
