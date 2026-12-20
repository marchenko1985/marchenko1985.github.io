# Capture a flame graph from a running .NET process in Kubernetes

I needed a CPU profile from an already running pod. I originally installed a .NET 7 SDK inside the container. Prefer a compatible diagnostics image or a prepared environment with access to the process and its diagnostics socket.

```bash
dotnet-trace ps
dotnet-trace collect -p 1 --duration 00:00:30 --output /tmp/demo.nettrace
```

Run these where the target is visible, substituting the actual PID from `dotnet-trace ps`. The app ran as PID 1 in this pod. Verify matching permissions, diagnostics settings, shared temporary directory and free space. Collect during the slow operation.

Run the following on the workstation before the pod is replaced.

```bash
kubectl cp -n "$namespace" -c "$container" "$pod:/tmp/demo.nettrace" demo.nettrace
dotnet-trace convert --format Speedscope demo.nettrace
```

`kubectl cp` requires tar on the container side. Open the resulting Speedscope JSON in a trusted viewer. A wide stack accounts for many samples. It does not by itself prove an individual call was slow. Traces can include sensitive data. Use a short capture, protect the files and remove the temporary copy when done.

[Earlier Node.js experiment](https://www.youtube.com/watch?v=P-SqxhVvSwI)
