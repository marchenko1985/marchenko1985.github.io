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
