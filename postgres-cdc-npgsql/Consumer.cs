using Npgsql;
using Npgsql.Replication;
using Npgsql.Replication.PgOutput;
using Npgsql.Replication.PgOutput.Messages;

var cs = Environment.GetEnvironmentVariable("DEMO_DB")
    ?? throw new InvalidOperationException("Set DEMO_DB first.");
using var stop = new CancellationTokenSource();
Console.CancelKeyPress += (_, e) => { e.Cancel = true; stop.Cancel(); };
var ct = stop.Token;

await using var writer = new NpgsqlConnection(cs);
await writer.OpenAsync(ct);
await using var stream = new LogicalReplicationConnection(cs);
await stream.Open(ct);
var slot = new PgOutputReplicationSlot("demo_slot");
var options = new PgOutputReplicationOptions("demo_pub", PgOutputProtocolVersion.V1, binary: true);
var batch = new List<Sale>();

try
{
    await foreach (var message in stream.StartReplication(slot, options, ct))
    {
        switch (message)
        {
            case BeginMessage:
                batch.Clear();
                break;
            case RelationMessage:
                break;
            case InsertMessage insert when insert.Relation.Namespace == "public"
                                          && insert.Relation.RelationName == "events":
                var row = new Dictionary<string, object>();
                await foreach (var field in insert.NewRow.WithCancellation(ct))
                    row[field.GetFieldName()] = await field.Get(ct);
                batch.Add(new Sale((long)row["id"], (DateTime)row["ingested_at"],
                    (string)row["currency"], (decimal)row["amount"] * (decimal)row["price"]));
                break;
            case CommitMessage commit:
                await Apply(batch, writer, ct);
                stream.SetReplicationStatus(commit.TransactionEndLsn);
                await stream.SendStatusUpdate(ct);
                Console.WriteLine($"Acknowledged {batch.Count} inserts at {commit.TransactionEndLsn}");
                break;
            default:
                throw new NotSupportedException(message.GetType().Name);
        }
    }
}
catch (OperationCanceledException) when (ct.IsCancellationRequested) { }

static async Task Apply(List<Sale> batch, NpgsqlConnection db, CancellationToken ct)
{
    await using var tx = await db.BeginTransactionAsync(ct);
    foreach (var sale in batch)
    {
        const string sql = """
            WITH fresh AS (
              INSERT INTO public.applied_events VALUES ($1)
              ON CONFLICT DO NOTHING RETURNING id
            )
            INSERT INTO public.minute_totals AS t (bucket, currency, n, native_value)
            SELECT date_trunc('minute', $2::timestamptz, 'UTC'), $3, 1, $4 FROM fresh
            ON CONFLICT (bucket, currency) DO UPDATE
            SET n = t.n + 1, native_value = t.native_value + excluded.native_value
            """;
        await using var cmd = new NpgsqlCommand(sql, db, tx);
        cmd.Parameters.AddWithValue(sale.Id);
        cmd.Parameters.AddWithValue(sale.Time);
        cmd.Parameters.AddWithValue(sale.Currency);
        cmd.Parameters.AddWithValue(sale.Value);
        await cmd.ExecuteNonQueryAsync(ct);
    }
    await tx.CommitAsync(ct);
}

record Sale(long Id, DateTime Time, string Currency, decimal Value);
