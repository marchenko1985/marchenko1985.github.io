# Trace heavy disk reads to InfluxDB on MicroK8s

I suspected the server was short of disk capacity. Sorting by reads in `sudo iotop` showed five or six InfluxDB entries, each reading roughly 1 MB/s. In this cluster InfluxDB provided storage for Grafana.

```bash
microk8s kubectl get po --all-namespaces | grep influx
```

After checking the deployment I restarted that monitoring workload. These are the names from the old cluster.

```bash
kubectl -n kube-system get deployment monitoring-influxdb-grafana-v4
kubectl -n kube-system rollout restart deployment monitoring-influxdb-grafana-v4
```

Disk activity returned to normal within minutes. This narrowed the problem to the workload. I did not establish what triggered the reads.

![Monitoring workload and disk activity after restart, step 1](image-20210323-120446.png)

![Monitoring workload and disk activity after restart, step 2](image-20210323-120539.png)
