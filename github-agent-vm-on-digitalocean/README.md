# Run a self-hosted GitHub Actions runner on a DigitalOcean droplet

I tried an Ubuntu 20.04 droplet in Frankfurt while investigating build capacity. The 2021 plan cost $40 per month for four vCPUs, 8 GB of memory and 160 GB of SSD storage. I did not record a performance comparison.

I used an unprivileged `github` account and the Linux x64 runner (then 2.280.1). Get the current package, checksum and temporary registration command from the repository’s Actions runner settings. Run configuration as that account. From the configured runner directory install the service explicitly for it.

```bash
sudo ./svc.sh install github
sudo ./svc.sh start
sudo ./svc.sh status
```

Yarn worked interactively but needed `/home/github/.yarn/bin` in the runner’s `.path`. Restart the service after changing it. The Docker group effectively grants root access, so isolate this runner from untrusted jobs and use a disposable VM when possible.
