using System.Collections;
using System.Collections.Concurrent;
using System.ComponentModel.DataAnnotations;
using System.Text;
using System.Text.Json;

using Microsoft.AspNetCore.Mvc;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

builder.Services.AddSingleton<Players>();
builder.Services.AddHostedService(p => p.GetRequiredService<Players>());

var app = builder.Build();

app.UseSwagger();
app.UseSwaggerUI();
app.UseAuthorization();
app.MapControllers();

app.Run();

public record Player(int Id, string Name, int Age);

[ApiController]
public class PlayersController : ControllerBase
{
    private readonly Players _players;

    public PlayersController(Players players)
    {
        _players = players;
    }

    [HttpGet("/players/count")]
    public ActionResult<long> Count() => _players.Count();

    [HttpGet("/players")]
    public ActionResult<IEnumerable<Player>> Read([FromQuery][Range(1, 100)] int take = 100, [FromQuery] int skip = 0)
    {
        return Ok(_players.OrderBy(p => p.Id).Skip(skip).Take(take));
    }

    [HttpGet("/players/young")]
    public ActionResult<IEnumerable<Player>> Young([FromQuery][Range(1, 100)] int take = 100, [FromQuery] int skip = 0)
    {
        return Ok(_players.Where(p => p.Age <= 21).OrderBy(p => p.Id).Skip(skip).Take(take));
    }

    [HttpPost("/players")]
    public ActionResult<Player> Save(Player player)
    {
        var saved = _players.Save(player);
        return Ok(saved);
    }

    [HttpDelete("/players/{id}")]
    public ActionResult Delete(int id)
    {
        var found = _players.FirstOrDefault(p => p.Id == id);
        if (found != null)
        {
          _players.Remove(found);
        }
        return NoContent();
    }

    [HttpGet("/players/snapshot")]
    public async Task<ActionResult<string>> Snapshot()
    {
        await _players.Snapshot();
        return Ok("DONE, i'm for internal use and exposed just for demo");
    }

    [HttpGet("/players/demo")]
    public ActionResult<IEnumerable<Player>> ReadDemo([FromQuery] int? maxAge = null)
    {
        return Ok(_players.Where(p => !maxAge.HasValue || p.Age <= maxAge.Value)
            .OrderBy(p => p.Id).Take(100));
    }
}

public class Players: BackgroundService, IEnumerable<Player>
{
    private static readonly string StoragePath = Path.Combine(AppContext.BaseDirectory, "data");
    private const string FileNamePrefix = "players";

    private static readonly ConcurrentDictionary<int, Player> _players = new ConcurrentDictionary<int, Player>();
    private readonly ConcurrentQueue<Log> _queue = new();
    private readonly SemaphoreSlim _semaphore = new(0);
    private readonly ILogger<Players> _logger;
    private string _log;

    public Players(ILogger<Players> logger)
    {
        _logger = logger;

        var ts = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        Directory.CreateDirectory(StoragePath);
        _log = Path.Join(StoragePath, $"{FileNamePrefix}.{ts}.log");

        var lastSnapshot = Directory.EnumerateFiles(StoragePath, $"{FileNamePrefix}.*.snapshot").MaxBy(x => x);
        if (lastSnapshot != null)
        {
            _logger.LogInformation("SNAPSHOT {LastSnapshot}", lastSnapshot);
            foreach(var l in File.ReadLines(lastSnapshot))
            {
                if (string.IsNullOrEmpty(l))
                {
                    continue;
                }
                try
                {
                    var player = JsonSerializer.Deserialize<Player>(l);
                    if (player == null)
                    {
                        continue;
                    }

                    _players[player.Id] = player;
                    // _logger.LogInformation("<<<<<<<<< {player}", player);
                }
                catch (Exception ex)
                {
                    _logger.LogWarning(ex, "unable to read '{L}'", l);
                }
            }
        }
    
        var readLogsStartingFrom = string.IsNullOrEmpty(lastSnapshot) ? -1 : long.Parse(Path.GetFileName(lastSnapshot).Split('.')[1]);

        foreach (var p in Directory.EnumerateFiles(StoragePath, $"{FileNamePrefix}.*.log").Where(x => long.Parse(Path.GetFileName(x).Split('.')[1]) >= readLogsStartingFrom).OrderBy(x => x))
        {
            _logger.LogInformation("WAL {P}", p);
            foreach (var l in File.ReadLines(p))
            {
                var log = JsonSerializer.Deserialize<Log>(l);
                if (log == null)
                {
                    continue;
                }

                switch (log.op)
                {
                    case "save":
                        _players[log.el.Id] = log.el;
                        break;
                    case "remove" when _players.ContainsKey(log.el.Id):
                        _players.Remove(log.el.Id, out _);
                        break;
                }

                _logger.LogInformation("WAL applied {Log}", log);
            }
        }
    }

    public IEnumerator<Player> GetEnumerator() => _players.Values.GetEnumerator();
    IEnumerator IEnumerable.GetEnumerator() => GetEnumerator();

    public Player Save(Player player)
    {
        if (player.Id == 0)
        {
            player = player with { Id = 1 + _players.Keys.DefaultIfEmpty().Max() };
        }
        Enqueue("save", player);
        _players[player.Id] = player;
        return player;
    }

    public bool Remove(Player player)
    {
        var result = _players.Remove(player.Id, out var removed);
        if (result)
        {
            Enqueue("remove", removed ?? player);
        }
        return result;
    }

    public async Task Snapshot()
    {
        var ts = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        _log = Path.Join(StoragePath, $"{FileNamePrefix}.{ts}.log"); // from now on we are going to write to the new log file, even in case of failure it does not matter because we are reading all logs greater than last snapshot
        var p = Path.Join(StoragePath, $"{FileNamePrefix}.{ts}.snapping");
        var nl = new ReadOnlyMemory<byte>(Encoding.ASCII.GetBytes("\n"));
    
        await using var fileStream = File.Create(p);
        await using var buffered = new BufferedStream(fileStream);
        foreach (var player in _players.Values)
        {
            await JsonSerializer.SerializeAsync(buffered, player);
            await buffered.WriteAsync(nl);
        }
        await buffered.DisposeAsync();
        await fileStream.DisposeAsync();
        
        File.Move(p, Path.ChangeExtension(p, ".snapshot"));
    }

    private void Enqueue(string op, Player player)
    {
        _queue.Enqueue(new Log(op, player, DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()));
        _semaphore.Release();
    }

    private record Log(string op, Player el, long ts);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        _logger.LogInformation("ExecuteAsync called");
        await _semaphore.WaitAsync(stoppingToken);
        _logger.LogInformation("Semaphore released");
        while (!stoppingToken.IsCancellationRequested)
        {
            if (!_queue.TryDequeue(out var result) || result == null) continue;
            await File.AppendAllTextAsync(_log, JsonSerializer.Serialize(result) + "\n", stoppingToken);
            _logger.LogInformation("Logged {Result}", result);
        }
    }
}