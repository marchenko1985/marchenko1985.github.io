# dotnet distributed cache

did you ever think about what actually does distributed cache brings?

```mermaid
flowchart TD
    lb[Load balancer] --> a[App 1] --> cache[Cache]
    lb --> b[App 2] --> cache
```

to me it seems like it is not an distributed cache but rather single point of failure

so here is an challange - lets implement our own distributed cache

## cache interface

so in general our cache should be something like:

```csharp
public interface INoCache<TKey, TVal> where TKey: IEquatable<TKey> where TVal: class
{
    TVal? Get(TKey key);
    void Set(TKey key, TVal val, TimeSpan? expire);
    void Remove(TKey key);
}
```

## cache impl

aka nothing special here, simple interface, which we may implement like:

```csharp
public class NoCache<TKey, TVal> : INoCache<TKey, TVal> where TKey : IEquatable<TKey> where TVal : class
{
    private readonly TimeSpan _timeSpan = TimeSpan.FromMinutes(10);
    private readonly IDictionary<TKey, Tuple<TVal, DateTime>> _dictionary = new Dictionary<TKey, Tuple<TVal, DateTime>>();
    private readonly ILogger<NoCache<TKey, TVal>> _logger;
    private Timer? _timer = null;

    public NoCache(ILogger<NoCache<TKey, TVal>> logger)
    {
        _logger = logger;
        _timer = new Timer(RemoveExpiredItems, null, TimeSpan.Zero, TimeSpan.FromMinutes(1));
    }

    public TVal? Get(TKey key)
    {
        if (!_dictionary.ContainsKey(key))
        {
            return null;
        }

        if (_dictionary[key].Item2 < DateTime.Now)
        {
            _dictionary.Remove(key);
            return null;
        }
        
        return _dictionary[key].Item1;
    }

    public void Set(TKey key, TVal val, TimeSpan? expire = null)
    {
        _dictionary[key] = new Tuple<TVal, DateTime>(val, DateTime.Now.Add(expire ?? _timeSpan));
    }

    public void Remove(TKey key)
    {
        _dictionary.Remove(key);
    }
    
    private void RemoveExpiredItems(object? state)
    {
        foreach (var key in _dictionary.Keys)
        {
            if (_dictionary[key].Item2 < DateTime.Now)
            {
                _dictionary.Remove(key);
                _logger.LogInformation("Timer removing expired {Key}", key);
            }
        }
    }
}
```

## cache usage

to use it we gonna need some fake api, aka:

```csharp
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
```

we are pretending like if it was real service talking to some kind of database and caching responses

## distributed cache

and now is a fun part we will have something like this:

```mermaid
flowchart TD
    lb[Load balancer] --> a[App 1]
    lb --> b[App 2]
    a <-.-> b
```

idea here is that we somehow should notify other instances of app whenever something changed to cached items

to do so we will catch such changes into queue and in background notify all instances

here is the end result:

[Full example `Program.cs`](Program.cs)

take a closer look at how we are syncing changes in `Sync` method

we are utilizing ability of DNS to return to us all ip addresses of all instances of our app

here are followup files to wire everything up

**Dockerfile**

`Dockerfile`

```dockerfile
FROM mcr.microsoft.com/dotnet/sdk:6.0 as build
WORKDIR /app

COPY *.csproj .
RUN dotnet restore

COPY . .
RUN dotnet publish -c Release -o publish


FROM mcr.microsoft.com/dotnet/aspnet:6.0
WORKDIR /app
RUN apt update && apt install -y netcat dnsutils curl iputils-ping
COPY --from=build /app/publish .
EXPOSE 80
ENV ASPNETCORE_ENVIRONMENT=Production
ENTRYPOINT [ "dotnet", "DistributedCache.dll"]
```

**kube.yml**

[Full example `kube.yml`](kube.yml)

we are utilizing so called "headless" kubernetes service, it does mean, that inside kubernetes, whenever we are trying to resolve our service, we will receive all desired ip addresses which we may traverse

Notes:

- yes, of course it may be done in parallel, also we should use keepalive connections and etc but for demo it is good enough already
- alternatively we may talk directly to kubernetes api to get all instances but it will be much more complicated without any need, but on the other hand we can catch addition of new instancess and fullfill their cache
- indeed there is possibility for race conditions - but that is a tradeoff in comparison to single point of failure (ok, you may deploy highly available cache - but how can you be sure it wont have same race conditions)

[Original dependencies and project settings](dependencies.txt)
