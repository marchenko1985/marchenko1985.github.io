# Connect a Windows Docker client to a Linux VM with mutual TLS

I provisioned a Docker daemon in a Vagrant guest named `docker.vm` and pointed the Windows client at TCP port 2376. The important detail was the identity in the server certificate. Connecting by IP produced `x509: cannot validate certificate ... because it doesn't contain any IP SANs`.

My old conclusion that Docker always required a fully qualified name was too broad. A DNS connection requires a matching DNS subject alternative name. An IP connection requires that IP in an IP subject alternative name.

With the host resolving correctly and the client certificate, private key and trusted CA available in a protected directory, my test was

```bat
docker.exe --tlsverify --tlscacert=ca.pem --tlscert=cert.pem --tlskey=key.pem -H tcp://docker.vm:2376 ps
```

The equivalent client settings were `DOCKER_HOST=tcp://docker.vm:2376`, `DOCKER_TLS_VERIFY=1` and `DOCKER_CERT_PATH` pointing at the client files. Keep the server key and CA signing key out of shared folders. Docker daemon access is highly privileged. The old unauthenticated port 2375 experiment is omitted.

[Original TLS provisioning reference](https://sheerun.net/2014/05/17/remote-access-to-docker-with-tls/).
