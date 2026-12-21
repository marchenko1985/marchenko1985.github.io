using System.Collections.Immutable;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.CSharp.Syntax;
using Microsoft.CodeAnalysis.Diagnostics;

[DiagnosticAnalyzer(LanguageNames.CSharp)]
public sealed class EnforceProjectionAnalyzer : DiagnosticAnalyzer
{
    private static readonly DiagnosticDescriptor Rule = new DiagnosticDescriptor(
        "EFProjection", "Project the query", "Use Select before {0}",
        "Usage", DiagnosticSeverity.Error, isEnabledByDefault: true);

    public override ImmutableArray<DiagnosticDescriptor> SupportedDiagnostics =>
        ImmutableArray.Create(Rule);

    public override void Initialize(AnalysisContext context)
    {
        context.EnableConcurrentExecution();
        context.ConfigureGeneratedCodeAnalysis(GeneratedCodeAnalysisFlags.None);
        context.RegisterCompilationStartAction(start =>
        {
            var dbSet = start.Compilation.GetTypeByMetadataName("Microsoft.EntityFrameworkCore.DbSet`1");
            if (dbSet == null) return;

            bool IsSet(SyntaxNodeAnalysisContext ctx, ExpressionSyntax expr) =>
                SymbolEqualityComparer.Default.Equals(
                    ctx.SemanticModel.GetTypeInfo(expr, ctx.CancellationToken).Type?.OriginalDefinition,
                    dbSet);

            start.RegisterSyntaxNodeAction(ctx =>
            {
                var ret = (ReturnStatementSyntax)ctx.Node;
                if (ret.Expression != null && IsSet(ctx, ret.Expression))
                    ctx.ReportDiagnostic(Diagnostic.Create(Rule, ret.GetLocation(), "returning a DbSet"));
            }, SyntaxKind.ReturnStatement);

            start.RegisterSyntaxNodeAction(ctx =>
            {
                var call = (InvocationExpressionSyntax)ctx.Node;
                if (call.Expression is not MemberAccessExpressionSyntax access) return;
                var terminal = access.Name.Identifier.ValueText;
                if (terminal is not ("ToList" or "First" or "FirstOrDefault" or "ToListAsync")) return;

                var source = access.Expression;
                while (source is InvocationExpressionSyntax step &&
                       step.Expression is MemberAccessExpressionSyntax member)
                {
                    if (member.Name.Identifier.ValueText == "Select") return;
                    source = member.Expression;
                }

                if (IsSet(ctx, source))
                    ctx.ReportDiagnostic(Diagnostic.Create(Rule, access.Name.GetLocation(), terminal));
            }, SyntaxKind.InvocationExpression);
        });
    }
}
