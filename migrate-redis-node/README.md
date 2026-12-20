# Replace a Windows Redis node while keeping Sentinel quorum

In Redis for Windows 3.2.100, srv17 was primary. I wanted to retire it and add srv16. The replacement did not need to become primary. The final output showed **srv12** as primary with srv16 and srv15 online as replicas.

## Add capacity before removing a node

I checked the new host’s `bind` address, installed Redis and Sentinel as separate Windows services and started the named Sentinel service with `sc.exe start redissentinel`. The packaged Redis service wrapper did not handle the custom service name as I expected.

I set `slaveof` in the new Redis configuration to the existing primary on port 6379. On srv16, `INFO replication` initially showed `role:slave` and srv17 as upstream. For Sentinel I used the existing group name `mycluster` and quorum 2. The monitor needs the current primary’s IP on this version. I verified discovery before saving the configurations.

```bash
redis-cli -h srv16 info replication
redis-cli -h srv16 -p 26379 sentinel get-master-addr-by-name mycluster
redis-cli -h srv16 -p 26379 sentinel ckquorum mycluster
```

## Check each transition

Before failover the quorum check reported four usable Sentinels. I issued `SENTINEL FAILOVER mycluster` manually and checked the elected primary again. A forced failover is asynchronous. Check replication lag, protect writes and verify clients have switched before retiring anything.

One comment in my log said to turn off srv16. That contradicts the migration goal and the recorded result. Identify the retiring host by its endpoint and current role before stopping services. After the old Redis instance went away, srv12 reported two connected replicas with lag values of 0 and 1. After the old Sentinel went away, `CKQUORUM` reported three usable Sentinels.

The remaining Sentinels remembered the removed node. I used `SENTINEL RESET mycluster` and `SENTINEL FLUSHCONFIG` on each in turn. Reset also clears discovery state, so allow rediscovery and verify quorum between nodes. I never tested the proposed rollback.
