# Catching an EF Core query at build time with Roslyn

I wanted the compiler to flag an endpoint that accidentally returned every column of a blog post when the page only needed titles. In the same experiment I tried generating an enum from the properties of `Post` so references like `PostField.Title` would follow changes to the model.

These are two different jobs. An analyzer can reject a call at its source location. A generator can add a new type to the compilation. Neither needs a running application or database.

## Two ways the first version missed

The archived endpoint used `db.Posts.Select(p => new { title = p.Title }).ToList()`. I rebuilt the compiler extensions against a small fixture and changed one expression at a time.

| Expression | Original analyzer | Revised analyzer |
| --- | --- | --- |
| `return posts;` in a method body | Error | Error |
| `posts.ToList()` | Error | Error |
| `posts.Where(p => p.Id > 0).ToList()` | Passed | Error |
| `posts.Select(p => p.Title).ToList()` | Passed | Passed |

The old analyzer walked back through the calls looking for `Select`. Then it asked Roslyn for the type of the expression immediately before `ToList`. After `Where` that expression was an `IQueryable<Post>`. The analyzer had already walked back to the original `DbSet<Post>` and discarded that information.

The generator had a separate problem. Its syntax filter looked for a `ClassDeclarationSyntax` named Post. The web app declared a **record**. Referencing the generated enum in my test produced `CS0103: The name 'PostField' does not exist in the current context`.

## Rebuild the smaller example

I used the .NET 10 SDK, Roslyn 4.14.0 and EF Core 10.0.7. The original web project used EF Core SQLite 9.0.5. This reconstruction puts both compiler extensions in one project. Create sibling directories named `Rules` and `Demo`.

Save [EnforceProjectionAnalyzer.cs](EnforceProjectionAnalyzer.cs) and [PostFieldEnumGenerator.cs](PostFieldEnumGenerator.cs) in Rules. Use this for `Rules/Rules.csproj`.

```xml
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>netstandard2.0</TargetFramework>
    <LangVersion>latest</LangVersion>
    <EnforceExtendedAnalyzerRules>true</EnforceExtendedAnalyzerRules>
    <NoWarn>$(NoWarn);RS2008</NoWarn>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="Microsoft.CodeAnalysis.CSharp" Version="4.14.0" PrivateAssets="all" />
  </ItemGroup>
</Project>
```

The important part of `Demo/Demo.csproj` is the project reference. The compiler loads the output as an analyzer assembly. The application doesn't need to reference Roslyn at runtime.

```xml
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../Rules/Rules.csproj" OutputItemType="Analyzer" ReferenceOutputAssembly="false" />
    <PackageReference Include="Microsoft.EntityFrameworkCore" Version="10.0.7" />
  </ItemGroup>
</Project>
```

Start with a passing `Demo/Queries.cs`.

```csharp
using Microsoft.EntityFrameworkCore;

public record Post(int Id, string Title);

public class Queries
{
    public object Project(DbSet<Post> posts) =>
        posts.Select(p => p.Title).ToList();

    public object Field() => PostField.Title;
}
```

Run `dotnet build Demo` from the parent directory. Then add this method to Queries and build again.

```csharp
public object Filter(DbSet<Post> posts) =>
    posts.Where(p => p.Id > 0).ToList();
```

I got `error EFProjection: Use Select before ToList` on the terminal call. Moving the projection before materialization fixes it. Filtering rows and selecting columns are independent operations.

## What changed inside the compiler extensions?

The revised analyzer keeps the receiver it reached while walking the chain.

```csharp
var source = access.Expression;
while (source is InvocationExpressionSyntax step &&
       step.Expression is MemberAccessExpressionSyntax member)
{
    if (member.Name.Identifier.ValueText == "Select") return;
    source = member.Expression;
}
```

It resolves the type of that final source and compares its original generic definition with the symbol for `Microsoft.EntityFrameworkCore.DbSet` of arity one. This avoids matching a type by a string prefix.

The generator looks up the type by metadata name and asks for its public readable instance properties. That includes the properties synthesized for positional record parameters. It also avoids generating the same file once per partial declaration. The example deliberately uses a global `Post` type. For a namespaced model change the lookup to its fully qualified name, such as `Blog.Models.Post`.

To see the enum on disk, run `dotnet build Demo -t:Rebuild -p:EmitCompilerGeneratedFiles=true` and look for `PostField.g.cs` under `Demo/obj`. The generated names are useful for compilation checks. Don't persist their implicit integer values because reordering properties can change them.

## Where the rule stops

This is a narrow convention for read endpoints. A tracking query used to update an entity might legitimately need the full object. A rule applied to every project would also miss aliases typed as IQueryable, query syntax and calls through helpers. It accepts a method named Select, even `Select(p => p)`. It doesn't verify the resulting SQL or enforce access control.

For a wider rollout I'd resolve method symbols, scope the rule to the read layer and test those counterexamples before making the diagnostic a build error.
