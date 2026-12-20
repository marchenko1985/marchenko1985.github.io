using System;
using System.ComponentModel;
using System.IO;
using System.Linq;
using System.Text;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Text;

namespace SqlConstants
{

  [Generator]
  public class Generator : ISourceGenerator
  {
    public void Initialize(GeneratorInitializationContext context)
    {
      // throw new NotImplementedException();
    }

    public void Execute(GeneratorExecutionContext context)
    {
      var sb = new StringBuilder(@"
namespace Demo
{
    public static partial class Sql
    {
        public static void World() => System.Console.WriteLine(""ACME"");

");
      sb.Append(@"");
      foreach (var file in context.AdditionalFiles.Where(file => file.Path.EndsWith(".sql")))
      {
        var name = Path.GetFileNameWithoutExtension(file.Path);

        var content = file.GetText(context.CancellationToken)?.ToString().Replace("\"", "\"\"");

        // if (!content.Contains("SELECT * ")) throw new Exception("QUERIES MUST BE WILDCARDED");

        sb.AppendLine($"public const string {name} = @\"{content}\";");
        // sb.AppendLine($"public static CompaniesByNameContains(this IDbConnection con, {content} + " WHERE name Container(name) ", string name ) {}");
      }

      sb.Append(@"
    }
}");

      context.AddSource("Sql.g.cs", sb.ToString());

    }
  }
}
