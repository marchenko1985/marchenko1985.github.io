# After Redis fails over, where does a Kubernetes client write?

In May 2019 I was exploring high availability for Redis on Kubernetes. My smallest lab had two Redis instances and one Sentinel. I kept coming back to a question that a replica count couldn't answer. If the second Redis instance takes over, how does a client that knows only one Service address find it?

## Starting two pods

One version used a ReplicaSet with two pods. A startup script looked for a peer, ran `INFO replication` against it and wrote a `slaveof` line into the local Redis configuration if it found a primary. That was the spelling in the Redis 5 experiment.

The problem is the other branch. If a pod sees no primary, should it start as one? Both pods can reach that conclusion during a simultaneous startup. A network partition can look the same as a missing peer. I wouldn't let a failed lookup authorize a promotion.

## Ask Sentinel for a name

Another version gave the pair a logical name, `demo`. These are the relevant lines of the generated Sentinel configuration with an example initial address.

```text
sentinel monitor demo 10.0.0.10 6379 1
sentinel down-after-milliseconds demo 5000
sentinel client-reconfig-script demo /usr/local/bin/reconfigure.sh
```

The startup script asked the Kubernetes Service named `sentinel` for the current primary. Run this from somewhere that can resolve the Service and reach the returned Redis address.

```sh
redis-cli -h sentinel -p 26379 SENTINEL CKQUORUM demo
redis-cli --raw -h sentinel -p 26379 SENTINEL GET-MASTER-ADDR-BY-NAME demo
```

The second command returns the host and port on separate lines. The old script piped it through `head -n 1` and assumed port 6379. For a manual check, use both values and run `redis-cli -h HOST -p PORT ROLE`. The first result should be `master`. Repeat after a controlled failover and check that the client reconnects to the new address.

## The gap between promotion and routing

I tried two ways to observe a change. A notification script watched for `+switch-master`. A separate client reconfiguration hook received the old and new endpoints directly. This is a shorter version of the second script.

```sh
#!/bin/sh
# Arguments are name, role, state, old host, old port, new host, new port.
printf '%s moved from %s:%s to %s:%s\n' "$1" "$4" "$5" "$6" "$7"
```

That hook logged the change. It never redirected a connection. I also tried to patch a pod selected by IP through the Kubernetes API. The saved result was **Method not allowed**. I had sent PATCH to the pods collection with a field selector. A selector can narrow a list, but a patch needs a named resource.

Even a successful label change would leave two problems. A Service selecting both Redis pods can send a new write connection to a replica, and changing the endpoints doesn't move an existing TCP connection. I would use a Sentinel-aware client that rediscovers the primary on reconnect and can reach the addresses Sentinel advertises. If the application must use a single Service, something has to keep its write endpoints in sync with Redis roles and the client still has to reconnect.

One Sentinel with quorum one was enough to explore the protocol. Losing that instance also loses automatic failover. For a real deployment I would start with three Sentinels across independent failure domains, quorum two, and test failure of an entire node. Sentinel needs a majority to authorize failover. Redis replication is asynchronous, so an acknowledged write can still be lost.

The archive shows the discovery commands and the unfinished routing experiment. For a separate migration where I recorded the actual primary change, see [moving a Redis node](/migrate-redis-node/).

## Let HAProxy check the Redis role

A later workshop tried another way to give clients one address. Sentinel still handles promotion. HAProxy asks each Redis server which role it currently reports and routes new connections to a server that answers `role:master`. A replica answers `PING` too, so a successful ping alone is insufficient.

Here is a stripped-down version for two unauthenticated Redis processes on the same test machine. Bind the proxy to loopback as well.

```haproxy
defaults
    mode tcp
    timeout connect 1s
    timeout client 30s
    timeout server 30s
    timeout check 1s

listen redis-writes
    bind 127.0.0.1:16379
    option tcp-check
    tcp-check connect
    tcp-check send PING\r\n
    tcp-check expect string +PONG
    tcp-check send INFO\ replication\r\n
    tcp-check expect string role:master
    server a 127.0.0.1:16380 check inter 1s rise 2 fall 2
    server b 127.0.0.1:16381 check inter 1s rise 2 fall 2
```

Start A as primary and B as its replica. Validate the file with `haproxy -c -f redis.cfg`, then run `haproxy -db -f redis.cfg`. After the checks pass, compare the server's run ID through the proxy and directly.

```sh
for port in 16379 16380 16381; do
  echo "$port"
  redis-cli -p "$port" INFO server | grep '^run_id:'
  redis-cli -p "$port" INFO replication | grep '^role:'
done
```

Repeat after a controlled role change. The proxy's run ID should follow the new primary. Open a fresh connection each time. The checks need time to converge and can't transfer an existing connection.

The workshop authenticated before sending PING. A protected deployment also needs an authorized health-check identity and appropriate transport security. The role check only reports each server's local view. If two isolated nodes both claim to be primary, both can pass. This check cannot enforce a single writer during a partition.

In a local replay with HAProxy 3.0.11 and Redis 6.2.14, I manually swapped the roles. The log briefly showed **two active servers**. B passed its checks before A timed out waiting for `role:master`. Four seconds after each setup, five fresh connections reached the expected primary and accepted writes. This tested routing after convergence. It didn't measure Sentinel election time or guarantee uninterrupted writes.
