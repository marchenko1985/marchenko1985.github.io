# What a local cache can still serve when Redis fails

Two app instances shared one Redis server. If A stores an entry in memory and B deletes it from Redis, A can keep returning stale bytes. I tried invalidating local entries with Redis key events.

```bash
docker run --rm --name redis -p 127.0.0.1:6379:6379 redis --notify-keyspace-events AKE
```

In another terminal run `docker exec -it redis redis-cli psubscribe '__key*__:*'`. Set a disposable key with `docker exec redis redis-cli set foo bar EX 5` and watch for the set and eventual expiry events.

The [cache wrapper](RedisDistributedCache.cs) reads memory before Redis and writes memory first. [Registration](Registration.cs) wires a [subscriber](RedisSubscriber.cs) into the host. The prototype listens for `expired`, `del` and `set` on database 0.

There are three gaps to check before relying on this design.

- Only warm local hits survive a Redis outage. Remote misses and writes can still throw. A failed remote write can leave a local value other replicas never see.
- The `Api` instance prefix changes the key on the wire. Convert the Redis key to the same string used by `IMemoryCache`. The example passes a RedisValue directly. Hash writes can also emit `hset` instead of `set`.
- Pub/Sub misses events while disconnected. Bound local lifetimes and flush or resynchronize after reconnect. Test with two processes, including a delete during a network interruption.

[Original dependencies](dependencies.txt)
