using System.Linq;
using System.Text;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Text;

[Generator]
public sealed class PostFieldEnumGenerator : IIncrementalGenerator
{
    public void Initialize(IncrementalGeneratorInitializationContext context)
    {
        var post = context.CompilationProvider.Select(
            (compilation, _) => compilation.GetTypeByMetadataName("Post"));

        context.RegisterSourceOutput(post, (output, type) =>
        {
            if (type == null) return;

            var fields = type.GetMembers().OfType<IPropertySymbol>()
                .Where(p => !p.IsStatic && !p.IsIndexer &&
                    p.GetMethod?.DeclaredAccessibility == Accessibility.Public)
                .Select(p => "    @" + p.Name + ",");
            var source = "public enum PostField\n{\n" +
                string.Join("\n", fields) + "\n}\n";
            output.AddSource("PostField.g.cs", SourceText.From(source, Encoding.UTF8));
        });
    }
}
