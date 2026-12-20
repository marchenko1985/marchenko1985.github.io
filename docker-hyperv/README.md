# Control Docker in an Ubuntu Hyper-V guest from Windows

In my [2015 walkthrough](https://www.youtube.com/watch?v=eQ40Tx0F8Yc) the Windows executable was the client. The daemon ran inside an Ubuntu 15.04 guest named `hvd`. That distinction explained why `docker info` reported Linux.

I gave the server and client separate certificates signed by the same CA. The daemon used `server-cert.pem`, `server-key.pem` and `ca.pem`. The Windows client directory contained `cert.pem`, `key.pem` and `ca.pem`. The server certificate must cover the hostname the client actually uses. Keep the CA signing key separate.

```bat
set DOCKER_TLS_VERIFY=1
set DOCKER_HOST=tcp://hvd:2376
set DOCKER_CERT_PATH=%USERPROFILE%\.docker\hvd
docker info | findstr "Operating System"
```

```text
Operating System: Ubuntu 15.04
```

At the time, setting `DOCKER_OPTS` in that guest did not reliably change the daemon startup command. Check the effective service configuration before diagnosing a client problem. Keep remote daemon access restricted and mutually authenticated.

I later used `docker-machine create -d hyper-v dev` and `docker-machine env dev` to automate VM creation and certificate setup. Docker Machine is retired. See also [the earlier certificate name mismatch](../../../2014/12/docker-provision/README.md).
