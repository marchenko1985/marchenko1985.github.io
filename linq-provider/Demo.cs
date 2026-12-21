#:property PublishAot=false
#:package Microsoft.Data.Sqlite.Core@10.0.7
#:package SQLitePCLRaw.provider.sqlite3@2.1.11
using Microsoft.Data.Sqlite;
using Queriable.Providers.Sqlite.Translation;
using Queriable.Providers.Sqlite;
using System.Collections;
using System.Linq.Expressions;
using System.Reflection;
using System.Text;

SQLitePCL.raw.SetProvider(new SQLitePCL.SQLite3Provider_sqlite3());
var path = Path.Combine(Path.GetTempPath(), $"{Guid.NewGuid():N}.db");
try
{
    using (var db = new SqliteConnection(new SqliteConnectionStringBuilder { DataSource = path, Pooling = false }.ToString()))
    {
        db.Open();
        using var seed = db.CreateCommand();
        seed.CommandText = """
            CREATE TABLE Track (TrackId INTEGER, GenreId INTEGER, Milliseconds INTEGER);
            INSERT INTO Track VALUES (1,1,200000),(2,1,210000),(3,1,220000),(4,1,230000),
                (5,1,240000),(6,1,250000),(7,1,260000),(8,2,270000);
            """;
        seed.ExecuteNonQuery();
    }

    var tracks = SqliteQueryable.From<Track>(path);
    int min = 200_000;
    var q = tracks.Where(t => t.GenreId == 1 && t.Milliseconds > min)
                  .OrderByDescending(t => t.Milliseconds).Take(5);
    var rows = q.ToList();
    Console.WriteLine(SqliteQueryable.LastSql);
    Console.WriteLine(string.Join(", ", rows.Select(t => t.TrackId)));
    Console.WriteLine($"Materialized count {rows.Count}, provider count {q.Count()}");
    Console.WriteLine(SqliteQueryable.LastSql);
}
finally
{
    SqliteConnection.ClearAllPools();
    File.Delete(path);
}

public sealed record Track(int TrackId, int GenreId, int Milliseconds);

namespace Queriable.Providers.Sqlite
{
    internal interface IAsyncQueryProvider : IQueryProvider
    {
        TResult ExecuteAsync<TResult>(Expression expression, CancellationToken cancellationToken = default);
    }

    public static class AsyncQueryableExtensions
    {
        public static Task<List<T>> ToListAsync<T>(
            this IQueryable<T> source, CancellationToken ct = default)
        {
            return EnsureAsync(source).ExecuteAsync<Task<List<T>>>(source.Expression, ct);
        }

        public static Task<int> CountAsync<T>(
            this IQueryable<T> source, CancellationToken ct = default)
        {
            var call = Expression.Call(
                typeof(Queryable),
                nameof(Queryable.Count),
                [typeof(T)],
                source.Expression);
            return EnsureAsync(source).ExecuteAsync<Task<int>>(call, ct);
        }

        public static Task<T> FirstAsync<T>(
            this IQueryable<T> source, CancellationToken ct = default)
        {
            var call = Expression.Call(
                typeof(Queryable),
                nameof(Queryable.First),
                [typeof(T)],
                source.Expression);
            return EnsureAsync(source).ExecuteAsync<Task<T>>(call, ct);
        }

        public static Task<T?> FirstOrDefaultAsync<T>(
            this IQueryable<T> source, CancellationToken ct = default)
        {
            var call = Expression.Call(
                typeof(Queryable),
                nameof(Queryable.FirstOrDefault),
                [typeof(T)],
                source.Expression);
            return EnsureAsync(source).ExecuteAsync<Task<T?>>(call, ct);
        }

        private static IAsyncQueryProvider EnsureAsync<T>(IQueryable<T> source)
        {
            if (source.Provider is IAsyncQueryProvider p) return p;
            throw new InvalidOperationException(
                "Async terminal requires an IAsyncQueryProvider. " +
                $"Got {source.Provider.GetType().FullName}.");
        }
    }
}

namespace Queriable.Providers.Sqlite
{
    internal class Query<T> : IOrderedQueryable<T>
    {
        public Query(QueryProvider provider)
        {
            Provider = provider;
            Expression = Expression.Constant(this);
        }

        public Query(QueryProvider provider, Expression expression)
        {
            Provider = provider;
            Expression = expression;
        }

        public Type ElementType => typeof(T);
        public Expression Expression { get; }
        public IQueryProvider Provider { get; }

        public IEnumerator<T> GetEnumerator()
        {
            var result = Provider.Execute<IEnumerable<T>>(Expression);
            return result.GetEnumerator();
        }

        IEnumerator IEnumerable.GetEnumerator() => GetEnumerator();
    }
}

namespace Queriable.Providers.Sqlite
{
    internal sealed class QueryProvider : IQueryProvider, IAsyncQueryProvider
    {
        private readonly string _connectionString;
        private readonly string _tableName;

        public QueryProvider(string connectionString, string tableName)
        {
            _connectionString = connectionString;
            _tableName = tableName;
        }


        public IQueryable<TElement> CreateQuery<TElement>(Expression expression)
            => new Query<TElement>(this, expression);

        public IQueryable CreateQuery(Expression expression)
        {
            var elementType = expression.Type.GenericTypeArguments[0];
            var queryType = typeof(Query<>).MakeGenericType(elementType);
            return (IQueryable)Activator.CreateInstance(queryType, this, expression)!;
        }


        public TResult Execute<TResult>(Expression expression) => (TResult)Execute(expression)!;

        public object? Execute(Expression expression)
        {
            var (plan, sql, parameters) = Prepare(expression);

            return plan.Terminal switch
            {
                Terminal.Count           => ExecuteScalarCount(sql, parameters),
                Terminal.First           => ExecuteFirst(expression, sql, parameters, orDefault: false),
                Terminal.FirstOrDefault  => ExecuteFirst(expression, sql, parameters, orDefault: true),
                _                        => ExecuteEnumerate(expression, sql, parameters),
            };
        }


        public TResult ExecuteAsync<TResult>(Expression expression, CancellationToken ct = default)
        {
            var (plan, sql, parameters) = Prepare(expression);

            var resultType = typeof(TResult);
            if (!resultType.IsGenericType || resultType.GetGenericTypeDefinition() != typeof(Task<>))
            {
                throw new NotSupportedException(
                    $"ExecuteAsync expects TResult = Task<T>, got {resultType.FullName}.");
            }
            var innerType = resultType.GenericTypeArguments[0];

            if (plan.Terminal == Terminal.Count)
                return (TResult)(object)ExecuteCountAsync(sql, parameters, ct);

            if (plan.Terminal is Terminal.First or Terminal.FirstOrDefault)
            {
                var method = typeof(QueryProvider)
                    .GetMethod(nameof(ExecuteFirstAsync), BindingFlags.Instance | BindingFlags.NonPublic)!
                    .MakeGenericMethod(innerType);
                return (TResult)method.Invoke(this,
                    [sql, parameters, plan.Terminal == Terminal.FirstOrDefault, ct])!;
            }

            if (!innerType.IsGenericType || innerType.GetGenericTypeDefinition() != typeof(List<>))
            {
                throw new NotSupportedException(
                    $"Async enumeration expects TResult = Task<List<T>>, got Task<{innerType.FullName}>. " +
                    "Use ToListAsync() on the query.");
            }
            var elementType = innerType.GenericTypeArguments[0];
            var listMethod = typeof(QueryProvider)
                .GetMethod(nameof(ExecuteToListAsync), BindingFlags.Instance | BindingFlags.NonPublic)!
                .MakeGenericMethod(elementType);
            return (TResult)listMethod.Invoke(this, [sql, parameters, ct])!;
        }


        private (QueryPlan Plan, string Sql, IReadOnlyList<(string Name, object? Value)> Parameters)
            Prepare(Expression expression)
        {
            var evaluated = PartialEvaluator.Evaluate(expression);
            var plan = QueryPlanBuilder.Build(evaluated);
            var (sql, parameters) = SqlEmitter.Emit(plan, _tableName);
            SqliteQueryable.RecordLastSql(sql);
            return (plan, sql, parameters);
        }


        private int ExecuteScalarCount(string sql, IReadOnlyList<(string, object?)> parameters)
        {
            using var conn = Open();
            using var cmd = CreateCommand(conn, sql, parameters);
            return (int)(long)cmd.ExecuteScalar()!;
        }

        private object? ExecuteFirst(
            Expression originalExpression,
            string sql,
            IReadOnlyList<(string, object?)> parameters,
            bool orDefault)
        {
            var elementType = GetQueryElementType(originalExpression);
            using var conn = Open();
            using var cmd = CreateCommand(conn, sql, parameters);
            using var reader = cmd.ExecuteReader();

            if (!reader.Read())
            {
                if (orDefault) return null;
                throw new InvalidOperationException("Sequence contains no elements.");
            }

            var materialize = GetMaterializer(elementType, reader);
            return materialize.DynamicInvoke(reader);
        }

        private IEnumerable<T> ExecuteEnumerate<T>(string sql, IReadOnlyList<(string, object?)> parameters)
        {
            using var conn = Open();
            using var cmd = CreateCommand(conn, sql, parameters);
            using var reader = cmd.ExecuteReader();
            var materialize = RecordMaterializer.Build<T>(reader);
            while (reader.Read())
                yield return materialize(reader);
        }

        private object ExecuteEnumerate(
            Expression originalExpression,
            string sql,
            IReadOnlyList<(string, object?)> parameters)
        {
            var elementType = GetQueryElementType(originalExpression);
            var method = typeof(QueryProvider)
                .GetMethod(nameof(ExecuteEnumerate),
                    BindingFlags.Instance | BindingFlags.NonPublic,
                    [typeof(string), typeof(IReadOnlyList<(string, object?)>)])!
                .MakeGenericMethod(elementType);
            return method.Invoke(this, [sql, parameters])!;
        }


        private async Task<int> ExecuteCountAsync(
            string sql, IReadOnlyList<(string, object?)> parameters, CancellationToken ct)
        {
            await using var conn = Open();
            await conn.OpenAsync(ct);
            await using var cmd = CreateCommand(conn, sql, parameters, connected: true);
            var scalar = await cmd.ExecuteScalarAsync(ct);
            return (int)(long)scalar!;
        }

        private async Task<T?> ExecuteFirstAsync<T>(
            string sql,
            IReadOnlyList<(string, object?)> parameters,
            bool orDefault,
            CancellationToken ct)
        {
            await using var conn = Open();
            await conn.OpenAsync(ct);
            await using var cmd = CreateCommand(conn, sql, parameters, connected: true);
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            if (!await reader.ReadAsync(ct))
            {
                if (orDefault) return default;
                throw new InvalidOperationException("Sequence contains no elements.");
            }
            var materialize = RecordMaterializer.Build<T>(reader);
            return materialize(reader);
        }

        private async Task<List<T>> ExecuteToListAsync<T>(
            string sql, IReadOnlyList<(string, object?)> parameters, CancellationToken ct)
        {
            await using var conn = Open();
            await conn.OpenAsync(ct);
            await using var cmd = CreateCommand(conn, sql, parameters, connected: true);
            await using var reader = await cmd.ExecuteReaderAsync(ct);
            var list = new List<T>();
            if (!await reader.ReadAsync(ct)) return list;
            var materialize = RecordMaterializer.Build<T>(reader);
            do { list.Add(materialize(reader)); } while (await reader.ReadAsync(ct));
            return list;
        }


        private SqliteConnection Open()
        {
            var conn = new SqliteConnection(_connectionString);
            conn.Open();
            return conn;
        }

        private static SqliteCommand CreateCommand(
            SqliteConnection conn,
            string sql,
            IReadOnlyList<(string Name, object? Value)> parameters,
            bool connected = true)
        {
            _ = connected; // kept for symmetry with async signature above
            var cmd = conn.CreateCommand();
            cmd.CommandText = sql;
            foreach (var (name, value) in parameters)
                cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
            return cmd;
        }

        private static Type GetQueryElementType(Expression expression)
        {
            if (expression.Type.IsGenericType
                && typeof(IQueryable).IsAssignableFrom(expression.Type))
            {
                return expression.Type.GenericTypeArguments[0];
            }
            return expression.Type;
        }

        private static Delegate GetMaterializer(Type elementType, SqliteDataReader reader)
        {
            var build = typeof(RecordMaterializer)
                .GetMethod(nameof(RecordMaterializer.Build))!
                .MakeGenericMethod(elementType);
            return (Delegate)build.Invoke(null, [reader])!;
        }
    }
}

namespace Queriable.Providers.Sqlite
{
    public static class SqliteQueryable
    {
        public static IQueryable<T> From<T>(string dbPath, string? tableName = null)
        {
            tableName ??= typeof(T).Name;
            var connectionString = new SqliteConnectionStringBuilder
            {
                DataSource = dbPath,
                Mode = SqliteOpenMode.ReadOnly,
            }.ToString();

            var provider = new QueryProvider(connectionString, tableName);
            return new Query<T>(provider);
        }


        public static string? LastSql { get; private set; }

        internal static void RecordLastSql(string sql) => LastSql = sql;
    }
}

namespace Queriable.Providers.Sqlite.Translation
{
    internal static class PartialEvaluator
    {
        public static Expression Evaluate(Expression expression)
        {
            var candidates = Nominator.Nominate(expression);
            return new SubtreeEvaluator(candidates).Visit(expression)!;
        }

        private sealed class Nominator : ExpressionVisitor
        {
            private readonly HashSet<Expression> _candidates = new();
            private bool _cannotBeEvaluated;

            public static HashSet<Expression> Nominate(Expression expression)
            {
                var n = new Nominator();
                n.Visit(expression);
                return n._candidates;
            }

            public override Expression? Visit(Expression? node)
            {
                if (node is null) return null;

                var savedCannot = _cannotBeEvaluated;
                _cannotBeEvaluated = false;
                base.Visit(node);

                if (!_cannotBeEvaluated)
                {
                    if (IsPartOfQuerySpine(node))
                        _cannotBeEvaluated = true;
                    else
                        _candidates.Add(node);
                }

                _cannotBeEvaluated |= savedCannot;
                return node;
            }

            private static bool IsPartOfQuerySpine(Expression node)
            {
                if (node.NodeType == ExpressionType.Parameter) return true;
                if (typeof(IQueryable).IsAssignableFrom(node.Type)) return true;
                return false;
            }
        }

        private sealed class SubtreeEvaluator : ExpressionVisitor
        {
            private readonly HashSet<Expression> _candidates;

            public SubtreeEvaluator(HashSet<Expression> candidates)
                => _candidates = candidates;

            public override Expression? Visit(Expression? node)
            {
                if (node is null) return null;
                return _candidates.Contains(node) ? Fold(node) : base.Visit(node);
            }

            private static Expression Fold(Expression node)
            {
                if (node.NodeType == ExpressionType.Constant) return node;
                var value = Expression.Lambda(node).Compile().DynamicInvoke();
                return Expression.Constant(value, node.Type);
            }
        }
    }
}

namespace Queriable.Providers.Sqlite.Translation
{
    internal enum Terminal { Enumerate, Count, First, FirstOrDefault }

    internal sealed record QueryPlan(
        IReadOnlyList<LambdaExpression> Wheres,
        IReadOnlyList<(LambdaExpression Key, bool Descending)> OrderBys,
        int? Skip,
        int? Take,
        Terminal Terminal);

    internal static class QueryPlanBuilder
    {
        public static QueryPlan Build(Expression expression)
        {
            var wheres = new List<LambdaExpression>();
            var orderBys = new List<(LambdaExpression, bool)>();
            int? skip = null;
            int? take = null;
            var terminal = Terminal.Enumerate;

            Walk(expression);
            return new QueryPlan(wheres, orderBys, skip, take, terminal);

            void Walk(Expression node)
            {
                switch (node)
                {
                    case ConstantExpression { Value: IQueryable }:
                        return;

                    case MethodCallExpression call when call.Method.DeclaringType == typeof(Queryable):
                        Walk(call.Arguments[0]);
                        Apply(call);
                        return;

                    default:
                        throw new NotSupportedException(
                            $"Unexpected expression node in SQLite provider: {node.NodeType} " +
                            $"({node.GetType().Name}).");
                }
            }

            void Apply(MethodCallExpression call)
            {
                switch (call.Method.Name)
                {
                    case nameof(Queryable.Where):
                        RequireArity(call, 2);
                        wheres.Add(Unquote(call.Arguments[1]));
                        break;

                    case nameof(Queryable.OrderBy):
                        RequireArity(call, 2);
                        orderBys.Clear();
                        orderBys.Add((Unquote(call.Arguments[1]), false));
                        break;

                    case nameof(Queryable.OrderByDescending):
                        RequireArity(call, 2);
                        orderBys.Clear();
                        orderBys.Add((Unquote(call.Arguments[1]), true));
                        break;

                    case nameof(Queryable.ThenBy):
                        RequireArity(call, 2);
                        orderBys.Add((Unquote(call.Arguments[1]), false));
                        break;

                    case nameof(Queryable.ThenByDescending):
                        RequireArity(call, 2);
                        orderBys.Add((Unquote(call.Arguments[1]), true));
                        break;

                    case nameof(Queryable.Take):
                        RequireArity(call, 2);
                        take = (int)((ConstantExpression)call.Arguments[1]).Value!;
                        break;

                    case nameof(Queryable.Skip):
                        RequireArity(call, 2);
                        skip = (int)((ConstantExpression)call.Arguments[1]).Value!;
                        break;

                    case nameof(Queryable.Count):
                        RequireNoPredicate(call);
                        terminal = Terminal.Count;
                        break;

                    case nameof(Queryable.First):
                        RequireNoPredicate(call);
                        terminal = Terminal.First;
                        break;

                    case nameof(Queryable.FirstOrDefault):
                        RequireNoPredicate(call);
                        terminal = Terminal.FirstOrDefault;
                        break;

                    default:
                        throw new NotSupportedException(
                            $"Queryable.{call.Method.Name} is not supported by the SQLite provider. " +
                            "Supported: Where, OrderBy[Descending], ThenBy[Descending], Take, Skip, " +
                            "Count, First, FirstOrDefault.");
                }
            }

            static void RequireArity(MethodCallExpression call, int expected)
            {
                if (call.Arguments.Count != expected)
                {
                    throw new NotSupportedException(
                        $"Queryable.{call.Method.Name} overload with {call.Arguments.Count} arguments " +
                        $"is not supported; expected {expected}.");
                }
            }

            static void RequireNoPredicate(MethodCallExpression call)
            {
                if (call.Arguments.Count > 1)
                {
                    throw new NotSupportedException(
                        $"Queryable.{call.Method.Name} with a predicate is not supported. " +
                        $"Chain .Where(pred).{call.Method.Name}() instead.");
                }
            }

            static LambdaExpression Unquote(Expression e) => e switch
            {
                UnaryExpression { NodeType: ExpressionType.Quote, Operand: LambdaExpression l } => l,
                LambdaExpression l => l,
                _ => throw new InvalidOperationException(
                    $"Expected a (possibly quoted) lambda, got {e.NodeType}."),
            };
        }
    }
}

namespace Queriable.Providers.Sqlite.Translation
{
    internal static class RecordMaterializer
    {
        public static Func<SqliteDataReader, T> Build<T>(SqliteDataReader reader)
        {
            var ctors = typeof(T).GetConstructors();
            if (ctors.Length != 1)
            {
                throw new NotSupportedException(
                    $"{typeof(T).Name} must have exactly one public constructor; " +
                    $"found {ctors.Length}. Records with one positional ctor are the " +
                    "intended shape for this demo.");
            }

            var ctor = ctors[0];
            var readerParam = Expression.Parameter(typeof(SqliteDataReader), "r");
            var args = new List<Expression>();

            foreach (var p in ctor.GetParameters())
            {
                var ordinal = reader.GetOrdinal(p.Name
                    ?? throw new InvalidOperationException("Constructor parameter has no name."));
                args.Add(BuildRead(readerParam, ordinal, p.ParameterType));
            }

            var newExpr = Expression.New(ctor, args);
            return Expression.Lambda<Func<SqliteDataReader, T>>(newExpr, readerParam).Compile();
        }

        private static Expression BuildRead(Expression readerParam, int ordinal, Type type)
        {
            var ordinalConst = Expression.Constant(ordinal);
            var underlying = Nullable.GetUnderlyingType(type);
            var readType = underlying ?? type;

            var readerGet = readType switch
            {
                _ when readType == typeof(int)      => nameof(SqliteDataReader.GetInt32),
                _ when readType == typeof(long)     => nameof(SqliteDataReader.GetInt64),
                _ when readType == typeof(decimal)  => nameof(SqliteDataReader.GetDecimal),
                _ when readType == typeof(bool)     => nameof(SqliteDataReader.GetBoolean),
                _ when readType == typeof(DateTime) => nameof(SqliteDataReader.GetDateTime),
                _ when readType == typeof(string)   => nameof(SqliteDataReader.GetString),
                _ => throw new NotSupportedException(
                    $"Materialization of column type {type.FullName} is not supported. " +
                    "Supported: int, long, decimal, bool, DateTime, string, and their nullable variants."),
            };

            var method = typeof(SqliteDataReader).GetMethod(readerGet, BindingFlags.Public | BindingFlags.Instance, [typeof(int)])!;
            Expression read = Expression.Call(readerParam, method, ordinalConst);

            if (underlying is not null)
                read = Expression.Convert(read, type);

            var needsNullGuard = underlying is not null || !type.IsValueType;
            if (!needsNullGuard)
                return read;

            var isDbNull = Expression.Call(
                readerParam,
                typeof(SqliteDataReader).GetMethod(nameof(SqliteDataReader.IsDBNull), [typeof(int)])!,
                ordinalConst);
            var nullLiteral = Expression.Constant(null, type);

            return Expression.Condition(isDbNull, nullLiteral, read);
        }
    }
}

namespace Queriable.Providers.Sqlite.Translation
{
    internal static class SqlEmitter
    {
        public static (string Sql, IReadOnlyList<(string Name, object? Value)> Parameters) Emit(
            QueryPlan plan, string tableName)
        {
            var sb = new StringBuilder();
            var parameters = new List<(string, object?)>();
            var ctx = new ParamContext();

            sb.Append(plan.Terminal == Terminal.Count ? "SELECT COUNT(*)" : "SELECT *");
            sb.Append(" FROM ");
            sb.Append(QuoteIdentifier(tableName));

            if (plan.Wheres.Count > 0)
            {
                sb.Append(" WHERE ");
                for (var i = 0; i < plan.Wheres.Count; i++)
                {
                    if (i > 0) sb.Append(" AND ");
                    var lambda = plan.Wheres[i];
                    var visitor = new SqlWhereVisitor(lambda.Parameters[0], sb, parameters, ctx);
                    visitor.Visit(lambda.Body);
                }
            }

            if (plan.Terminal != Terminal.Count)
            {
                if (plan.OrderBys.Count > 0)
                {
                    sb.Append(" ORDER BY ");
                    for (var i = 0; i < plan.OrderBys.Count; i++)
                    {
                        if (i > 0) sb.Append(", ");
                        var (key, desc) = plan.OrderBys[i];
                        sb.Append(QuoteIdentifier(ExtractColumnName(key)));
                        if (desc) sb.Append(" DESC");
                    }
                }

                var effectiveTake = plan.Terminal is Terminal.First or Terminal.FirstOrDefault
                    ? 1
                    : plan.Take;

                if (effectiveTake is int take)
                {
                    sb.Append(" LIMIT ");
                    sb.Append(take);
                }
                else if (plan.Skip is not null)
                {
                    sb.Append(" LIMIT -1");
                }

                if (plan.Skip is int skip)
                {
                    sb.Append(" OFFSET ");
                    sb.Append(skip);
                }
            }

            return (sb.ToString(), parameters);
        }


        private sealed class SqlWhereVisitor : ExpressionVisitor
        {
            private readonly ParameterExpression _rowParam;
            private readonly StringBuilder _sql;
            private readonly List<(string, object?)> _parameters;
            private readonly ParamContext _ctx;

            public SqlWhereVisitor(
                ParameterExpression rowParam,
                StringBuilder sql,
                List<(string, object?)> parameters,
                ParamContext ctx)
            {
                _rowParam = rowParam;
                _sql = sql;
                _parameters = parameters;
                _ctx = ctx;
            }

            protected override Expression VisitBinary(BinaryExpression node)
            {
                if (IsNullConstant(node.Right))
                    return VisitNullCompare(node.Left, node.NodeType);
                if (IsNullConstant(node.Left))
                    return VisitNullCompare(node.Right, node.NodeType);

                _sql.Append('(');
                Visit(node.Left);
                _sql.Append(node.NodeType switch
                {
                    ExpressionType.Equal              => " = ",
                    ExpressionType.NotEqual           => " <> ",
                    ExpressionType.LessThan           => " < ",
                    ExpressionType.LessThanOrEqual    => " <= ",
                    ExpressionType.GreaterThan        => " > ",
                    ExpressionType.GreaterThanOrEqual => " >= ",
                    ExpressionType.AndAlso            => " AND ",
                    ExpressionType.OrElse             => " OR ",
                    _ => throw new NotSupportedException(
                        $"Binary operator {node.NodeType} is not supported in SQLite provider WHERE. " +
                        "Supported: ==, !=, <, <=, >, >=, &&, ||.")
                });
                Visit(node.Right);
                _sql.Append(')');
                return node;
            }

            private Expression VisitNullCompare(Expression columnSide, ExpressionType op)
            {
                _sql.Append('(');
                Visit(columnSide);
                _sql.Append(op switch
                {
                    ExpressionType.Equal    => " IS NULL",
                    ExpressionType.NotEqual => " IS NOT NULL",
                    _ => throw new NotSupportedException(
                        $"Operator {op} against NULL is not supported; only == and !=.")
                });
                _sql.Append(')');
                return columnSide;
            }

            protected override Expression VisitUnary(UnaryExpression node)
            {
                if (node.NodeType is ExpressionType.Quote
                                    or ExpressionType.Convert
                                    or ExpressionType.ConvertChecked)
                {
                    return Visit(node.Operand)!;
                }

                if (node.NodeType == ExpressionType.Not)
                {
                    _sql.Append("NOT (");
                    Visit(node.Operand);
                    _sql.Append(')');
                    return node;
                }

                throw new NotSupportedException(
                    $"Unary operator {node.NodeType} is not supported in WHERE.");
            }

            protected override Expression VisitMember(MemberExpression node)
            {
                if (node.Expression == _rowParam)
                {
                    _sql.Append(QuoteIdentifier(node.Member.Name));
                    return node;
                }

                throw new NotSupportedException(
                    $"Member access '{node}' could not be translated — only " +
                    "direct row-parameter member references are supported " +
                    "(e.g. `t.Column`). Captured locals should have been folded " +
                    "by PartialEvaluator; if you see this, the captured value " +
                    "has an unsupported shape.");
            }

            protected override Expression VisitConstant(ConstantExpression node)
            {
                if (node.Value is null)
                {
                    _sql.Append("NULL");
                    return node;
                }

                var name = _ctx.NextParamName();
                _parameters.Add((name, node.Value));
                _sql.Append(name);
                return node;
            }

            protected override Expression VisitMethodCall(MethodCallExpression node)
            {
                if (node.Method.DeclaringType == typeof(string)
                    && node.Arguments.Count == 1
                    && node.Object is MemberExpression target
                    && node.Arguments[0] is ConstantExpression { Value: string value })
                {
                    var (prefix, suffix) = node.Method.Name switch
                    {
                        nameof(string.StartsWith) => ("", "%"),
                        nameof(string.EndsWith)   => ("%", ""),
                        nameof(string.Contains)   => ("%", "%"),
                        _ => throw new NotSupportedException(
                            $"string.{node.Method.Name} is not supported; only StartsWith/EndsWith/Contains."),
                    };
                    var pattern = prefix + EscapeLike(value) + suffix;
                    var name = _ctx.NextParamName();
                    _parameters.Add((name, pattern));

                    Visit(target);                      // emits Column
                    _sql.Append(" LIKE ");
                    _sql.Append(name);
                    _sql.Append(@" ESCAPE '\'");
                    return node;
                }

                throw new NotSupportedException(
                    $"Method call {node.Method.DeclaringType?.Name}.{node.Method.Name} " +
                    "is not supported by the SQLite provider's WHERE translator. " +
                    "Supported: string.StartsWith, string.EndsWith, string.Contains.");
            }

            private static bool IsNullConstant(Expression e) =>
                e is ConstantExpression c && c.Value is null;

            private static string EscapeLike(string s) =>
                s.Replace(@"\", @"\\").Replace("%", @"\%").Replace("_", @"\_");
        }


        private static string ExtractColumnName(LambdaExpression keySelector)
        {
            var body = keySelector.Body;
            if (body is UnaryExpression { NodeType: ExpressionType.Convert, Operand: var inner })
                body = inner;

            if (body is MemberExpression m && m.Expression == keySelector.Parameters[0])
                return m.Member.Name;

            throw new NotSupportedException(
                "ORDER BY key must be a direct member access (e.g. `t => t.Column`). " +
                "Computed sort keys are not supported in this demo.");
        }

        private static string QuoteIdentifier(string name) => $"[{name.Replace("]", "]]")}]";

        private sealed class ParamContext
        {
            private int _index;
            public string NextParamName() => $"@p{_index++}";
        }
    }
}
