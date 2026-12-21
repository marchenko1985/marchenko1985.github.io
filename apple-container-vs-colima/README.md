# Apple container or Colima for a multi-service development stack?

I expected to save memory by replacing one 16 GiB Colima VM with a small VM per container. On my Mac, the configured limit was a poor estimate of resident memory. The more immediate obstacle was getting an existing Compose application to start and find its services.

I tested Apple `container` 1.4.1 on an M5 Mac with 32 GB and macOS 27.0 in September 2026. Colima used Virtualization.framework, six CPUs, virtiofs and Docker CLI 29.8.1. Colima was already running fourteen containers during the measurements.

## Measure the host and the guest separately

| Observation | Host process RSS |
|---|---:|
| Colima VM, five samples two seconds apart | 2.51–2.55 GB |
| Five fresh Apple VMs running Alpine sleep | 1,890 MB total |
| Same five after about two idle minutes | 326 MB total |
| One Apple VM limited to 8 GB, initially idle | 538 MB |
| That VM after allocating 4 GB inside | 6,774 MB |
| 25 seconds after releasing the allocation | 6,296 MB |

Inside Colima, `free -m` reported 8,919 MiB used. Guest accounting and the RSS of a host process measure different things. Neither the configured limit nor RSS alone tells me the total cost to macOS. The idle and loaded cases also ran different workloads.

The useful result was how much the answer changed with sampling time. In the allocation test, RSS stayed high for at least 25 seconds. That observation cannot tell me whether memory would eventually return. For a repeat I would run the same workload on each runtime in isolation, record host memory pressure and swap, then wait through a second build and an idle period.

## Check how services find one another

```bash
container system start
container run -d --name web -p 8099:80 nginx:alpine
container list
curl -I http://localhost:8099
container run --rm alpine wget -O- http://web/
container stop web
container delete web
```

In my tests, published ports, direct connections by container IP and access to the Mac through the gateway worked. Bare service names on the tested network failed. A successful host request only verifies the published port. Try the service name from a second container and compare with its IP. I did not install the optional system DNS resolver.

Bidirectional bind mounts worked, including writes as a non-root user. Reading 5,000 small files took 0.31–0.47 seconds with Apple and 0.47–0.48 with Colima. There was little reason to switch for file sharing alone.

## Where I would use each

I kept Colima for the application. The Apple version I tested lacked a Docker-compatible socket and a built-in equivalent for our Compose workflow. Replacing command names would still leave service discovery, startup dependencies and Docker-aware tools to solve.

For a disposable Linux process, `container run --rm alpine true` took 0.65–0.68 seconds in three runs. That is the case I would try first. Before migrating a whole stack, repeat the networking checks with the current runtime and your actual service names.
