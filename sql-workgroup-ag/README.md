# Two Windows nodes were up. Why couldn't SQL Server create an availability group?

I had two SQL Server 2019 Standard instances on Windows Server 2022 VMs in Azure. Both Windows cluster nodes reported `Up`. SQL Server reported `IsHadrEnabled = 1` and `HadrManagerStatus = 1`. The database mirroring endpoint was started on TCP 5022. Then `CREATE AVAILABILITY GROUP` failed.

> An attempt to fail over or create an availability group failed. This operation is not supported when Always On Availability Groups is running under a remote Windows Server Failover Clustering (WSFC) cluster context.

I kept this failure because I would otherwise repeat the same checks, see the same green lights and wonder what I missed. The lab ended here. I didn't establish a root cause or demonstrate failover.

## From one VM to two

The first experiment provisioned a single VM, attached a data disk and restored an existing database. Two details from that setup matter when making a second copy.

- The application depended on server local time. The initialization script explicitly set the Windows time zone. A replica with a different zone can change what `GETDATE()` returns after failover.
- Azure attached the disk, then a guest script initialized every RAW disk and assigned the next free drive letter. I'd match the intended disk to its Azure LUN and verify paths on each host before formatting anything. An automatically assigned drive letter on one VM tells me nothing about the other.

For the second experiment each node had its own storage. The idea was to replicate the database between SQL Server instances, so the Windows cluster was created with `-NoStorage`.

## Which part of the setup did each check prove?

We used a workgroup cluster with a DNS administrative access point and certificate authentication between SQL Server endpoints. One early planning note concluded we needed Active Directory. Microsoft documents [domain-independent availability groups](https://learn.microsoft.com/en-us/sql/database-engine/availability-groups/windows/domain-independent-availability-groups?view=sql-server-ver15), including a workgroup configuration. A common primary DNS suffix and working name resolution on every node are part of that setup.

I'd run these checks from **both** nodes, substituting the peer's fully qualified name.

```powershell
Get-TimeZone
Get-Disk | Select-Object Number, FriendlyName, Location, PartitionStyle
Get-ClusterNode | Select-Object Name, State
Get-ClusterQuorum
Resolve-DnsName sql2.lab.example
Test-NetConnection sql2.lab.example -Port 5022
```

The lab used node majority with no witness. I'd configure a suitable witness before testing loss of either node in a two-node cluster. Both nodes being up only describes the current state. A successful TCP connection also leaves a question open. Can the peer authenticate with its certificate and does its mapped login have CONNECT on the endpoint?

## Ask SQL Server which cluster it sees

The scripts enabled Always On during initial machine setup, before the later script created the Windows cluster. The availability-group script included `ALTER SERVER CONFIGURATION SET HADR CLUSTER CONTEXT = LOCAL` and still recorded the remote-context error. There's no captured result proving that the context change took effect on both nodes.

On a rebuild I'd create and validate WSFC first, then enable Always On on each instance, restart the services as required and capture these results on both connections before creating a database.

```sql
SELECT @@SERVERNAME AS instance_name,
       SERVERPROPERTY('Edition') AS edition,
       SERVERPROPERTY('IsHadrEnabled') AS enabled,
       SERVERPROPERTY('HadrManagerStatus') AS manager_status;

SELECT cluster_name, quorum_type_desc, quorum_state_desc
FROM sys.dm_hadr_cluster;

SELECT member_name, member_state_desc, number_of_quorum_votes
FROM sys.dm_hadr_cluster_members;

SELECT name, state_desc, port
FROM sys.tcp_endpoints
WHERE type_desc = 'DATABASE_MIRRORING';
```

Compare the cluster name and membership with PowerShell. [sys.dm_hadr_cluster](https://learn.microsoft.com/en-us/sql/relational-databases/system-dynamic-management-views/sys-dm-hadr-cluster-transact-sql?view=sql-server-ver15) returns no row when the node lacks quorum. If either instance can't see the expected cluster, I'd stop here and inspect the SQL Server error log around service startup and the Windows cluster log. Recreating the endpoint or changing the backup sequence won't explain that discrepancy.

## A second issue in the saved SQL

The test database had a full backup and a log backup. The script requested two synchronous replicas with manual failover. It also omitted `BASIC` from the group options despite using Standard Edition. That's a separate issue from the observed cluster-context error.

For [SQL Server 2019 Standard](https://learn.microsoft.com/en-us/sql/database-engine/availability-groups/windows/basic-availability-groups-always-on-availability-groups?view=sql-server-ver15) I'd start with one database and two replicas. The intended shape of the statement is below. The replica names must match the actual instances.

```sql
CREATE AVAILABILITY GROUP [DemoAG]
WITH (BASIC)
FOR DATABASE [Demo]
REPLICA ON
  N'SQL1' WITH (
    ENDPOINT_URL = N'TCP://sql1.lab.example:5022',
    AVAILABILITY_MODE = SYNCHRONOUS_COMMIT,
    FAILOVER_MODE = MANUAL),
  N'SQL2' WITH (
    ENDPOINT_URL = N'TCP://sql2.lab.example:5022',
    AVAILABILITY_MODE = SYNCHRONOUS_COMMIT,
    FAILOVER_MODE = MANUAL);
```

This is a proposed correction. The remaining test would be to join the secondary, restore the required backup chain with NORECOVERY for manual seeding, join the database and wait for synchronization. Then commit a recognizable row, perform a planned failover and read it through the application's normal connection. That last step also exercises the listener and Azure networking, which none of the original health checks covered.
