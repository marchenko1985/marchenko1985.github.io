using System.Net;
using Microsoft.AspNetCore.Mvc;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddSingleton<IDateTimeProvider, DateTimeProvider>();
builder.Services.AddSingleton<NoCache<int, Player>>();
builder.Services.AddHostedService(p => p.GetRequiredService<NoCache<int, Player>>());

var app = builder.Build();

app.MapGet("/", ([FromServices] NoCache<int, Player> players) =>
{
    var player = players.Get(1);
    if (player != null) return player;
    player = new Player(1, "Player Number One", 1);
    players.Set(player.Id, player);
    return player;
});

app.MapGet("/{id:int}", ([FromServices] NoCache<int, Player> players, int id) =>
{
    var player = players.Get(id);
    if (player != null) return player;
    player = new Player(id, $"Player {id}", id);
    players.Set(player.Id, player);
    return player;
});

app.MapPost("/sync/players", app.Services.GetRequiredService<NoCache<int, Player>>().Sync);

app.Run();


public record Player(int Id, string Name, int Age);

public interface INoCache<TKey, TVal> where TKey: IEquatable<TKey> where TVal: class
{
    TVal? Get(TKey key);
    void Set(TKey key, TVal val, TimeSpan? expire);
    void Remove(TKey key);

    void Sync(NoCacheOperation<TKey, TVal> item);
}

public class NoCache<TKey, TVal> : BackgroundService, INoCache<TKey, TVal> where TKey : IEquatable<TKey> where TVal : class
{
    private readonly TimeSpan _timeSpan = TimeSpan.FromMinutes(10);
    private readonly SemaphoreSlim _semaphore = new(0);
    private readonly Queue<NoCacheOperation<TKey, TVal>> _queue = new();
    private readonly IDictionary<TKey, Tuple<TVal, DateTime>> _dictionary = new Dictionary<TKey, Tuple<TVal, DateTime>>();

    private readonly IDateTimeProvider _dateTimeProvider;
    private readonly ILogger<NoCache<TKey, TVal>> _logger;
    private Timer? _timer = null;

    public NoCache(IDateTimeProvider dateTimeProvider, ILogger<NoCache<TKey, TVal>> logger)
    {
        _dateTimeProvider = dateTimeProvider;
        _logger = logger;
        _timer = new Timer(RemoveExpiredItems, null, TimeSpan.Zero, TimeSpan.FromMinutes(1));
    }

    public TVal? Get(TKey key)
    {
        if (!_dictionary.ContainsKey(key))
        {
            return null;
        }

        if (_dictionary[key].Item2 < _dateTimeProvider.Now)
        {
            _dictionary.Remove(key);
            return null;
        }
        
        return _dictionary[key].Item1;
    }

    public void Set(TKey key, TVal val, TimeSpan? expire = null)
    {
        Enqueue(NoCacheOperationEnum.Set, key, val);
        _dictionary[key] = new Tuple<TVal, DateTime>(val, _dateTimeProvider.Now.Add(expire ?? _timeSpan));
    }

    public void Remove(TKey key)
    {
        Enqueue(NoCacheOperationEnum.Remove, key);
        _dictionary.Remove(key);
    }
    
    private void Enqueue(NoCacheOperationEnum operation, TKey key, TVal? val = null)
    {
        _queue.Enqueue(new NoCacheOperation<TKey, TVal>(operation, key, val));
        _semaphore.Release();
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        _logger.LogInformation("Background service started");
        await _semaphore.WaitAsync(stoppingToken);
        _logger.LogInformation("Semaphore released");
        while (!stoppingToken.IsCancellationRequested)
        {
            if (!_queue.TryDequeue(out var item) || item == null) continue;
            
            _logger.LogInformation("Dequeued {Item}", item);
            
            // TODO: each T have its own endpoint, all T have same headless service, move to configuration
            var host = Environment.GetEnvironmentVariable("NOCACHE_SYNC_HOST");
            if (string.IsNullOrEmpty(host)) continue;
            var client = new HttpClient();
            var addresses = await Dns.GetHostAddressesAsync(host, stoppingToken);
            foreach (var address in addresses)
            {
                if (address.ToString().Equals(Environment.GetEnvironmentVariable("MY_POD_IP"))) continue;
                await client.PostAsJsonAsync($"http://{address}/sync/players", item, cancellationToken: stoppingToken);
                _logger.LogInformation("Sent {Item} to {Address}", item, address);
            }
        }
    }
    
    private void RemoveExpiredItems(object? state)
    {
        foreach (var key in _dictionary.Keys)
        {
            if (_dictionary[key].Item2 < _dateTimeProvider.Now)
            {
                _dictionary.Remove(key);
                _logger.LogInformation("Timer removing expired {Key}", key);
            }
        }
    }

    public void Sync(NoCacheOperation<TKey, TVal> item)
    {
        if (item.Operation == NoCacheOperationEnum.Remove && _dictionary.ContainsKey(item.Key))
        {
            _dictionary.Remove(item.Key);
            _logger.LogInformation("Synced removal of {Key}", item.Key);
        }

        if (item.Operation == NoCacheOperationEnum.Set && !_dictionary.ContainsKey(item.Key) && item.Value != null)
        {
            _dictionary[item.Key] = new Tuple<TVal, DateTime>(item.Value, DateTime.UtcNow.Add(_timeSpan));
            _logger.LogInformation("Synced addition of {Item}", item.Value);
        }
    }
}

public enum NoCacheOperationEnum { Set, Remove }
public record NoCacheOperation<TKey, TValue>(NoCacheOperationEnum Operation, TKey Key, TValue? Value);

public interface IDateTimeProvider
{
    DateTime Now { get; }
}

public class DateTimeProvider : IDateTimeProvider
{
    public DateTime Now => DateTime.UtcNow;
}
