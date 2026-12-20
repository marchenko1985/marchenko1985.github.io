# Inspect an AppFabric cache and enable local invalidation notifications

Select the Windows Server AppFabric cluster before reading statistics. The reported size is in bytes.

```powershell
Use-CacheCluster
$stats = Get-CacheStatistics -CacheName ExampleCache
$stats.Size / 1MB
Get-CacheClusterHealth
```

If remote administration fails, check WinRM connectivity and permissions. Stopping or restarting the whole cluster flushes the cached data on every host.

For notification-based local caching, enable notifications on the named server cache (`Set-CacheConfig ExampleCache -NotificationsEnabled True` during maintenance) and configure the client as well.

```xml
<!-- local cache enabled -->
<localCache
  isEnabled="true"
  sync="NotificationBased"
  objectCount="100000"
  ttlValue="60" />
<clientNotification pollInterval="300" />
```

The client polls for changes. A write on one host can therefore leave another client briefly reading a stale local copy.
