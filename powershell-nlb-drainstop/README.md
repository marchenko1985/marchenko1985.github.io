# Drain a Windows NLB node before maintenance

Drain stops new load-balanced traffic while existing connections finish. Check the state after the timeout before touching the application.

```powershell
Get-NlbClusterNode
Stop-NlbClusterNode -HostName SRV09 -Drain -Timeout 10
Get-NlbClusterNode -HostName SRV09
```

After maintenance run `Start-NlbClusterNode -HostName SRV09` and check that the node converges with the cluster.
