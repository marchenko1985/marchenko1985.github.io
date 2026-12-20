# Capture a dotTrace snapshot from a .NET process in Kubernetes

I sorted the pods by CPU with `kubectl top pods --sort-by=cpu`. In the affected Linux x64 container I used `ps aux` to check that `dotnet` was PID 1. This image allowed installation of the JetBrains dotTrace Command Line Tools 2020.3.4.

```bash
# Inside the application container, from the unpacked tools directory
./dotTrace.sh attach 1 --timeout=60s --save-to=/root/snapshot.dtp
```

My trace produced `snapshot.dtp` and four sidecars numbered `.0000` through `.0003`. Copy **all** files into the same private directory. For each one use `kubectl cp POD:/root/snapshot.dtp ./snapshot.dtp` with its actual suffix. Select the right container with `-c` in a multi-container pod. The copy command needs tar in the image.

Check out the deployed revision in Rider and open the main file through dotTrace Profiler. Rider picks up the sidecars automatically. Trace files may contain application data and profiling adds overhead.
