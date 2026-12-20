# Route requests to scaled Docker Compose replicas with nginx-proxy

Only the proxy needs a fixed host port. Each `whoami` container listens on port 8000 and advertises the same `VIRTUAL_HOST`. The proxy watches Docker for changes to the upstream list.

```yaml
version: '3'

services:
  proxy:
    image: jwilder/nginx-proxy:alpine
    container_name: proxy
    ports:
      - 80:80
    volumes:
      - /var/run/docker.sock:/tmp/docker.sock:ro
    logging:
      driver: none

  whoami:
    image: jwilder/whoami
    ports:
      - 8000
    environment:
      VIRTUAL_HOST: localhost
```

```bash
docker compose up -d --scale whoami=5
curl http://localhost/
```

The original run used these older images. Repeat the request and compare the hostnames. The high host ports assigned by Docker are incidental. Using `expose` instead of `ports` for the replicas keeps them internal.

```text
$ curl http://localhost
I'm a9998f9cefbd

$ curl http://localhost
I'm 66d5e9d72b61

$ curl http://localhost
I'm 6bab17a8d614

$ curl http://localhost
I'm 103bac359b56

$ docker ps --format "{{.ID}}: {{.Ports}}" --filter ancestor=jwilder/whoami
a9998f9cefbd: 0.0.0.0:32791->8000/tcp
66d5e9d72b61: 0.0.0.0:32790->8000/tcp
6bab17a8d614: 0.0.0.0:32789->8000/tcp
103bac359b56: 0.0.0.0:32788->8000/tcp
de52272cac61: 0.0.0.0:32787->8000/tcp

$ curl http://localhost:32790
I'm 66d5e9d72b61
```

Treat the proxy as privileged. The read-only mount still lets it issue requests through the Docker socket.
