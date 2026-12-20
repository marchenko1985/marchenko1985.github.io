# Query the Docker Engine API through its Unix socket

On my Mac the Docker CLI reached the daemon through `/var/run/docker.sock`. Check `docker context inspect` first. Docker Desktop and rootless installations can use a different socket.

```bash
curl -s --unix-socket /var/run/docker.sock http://localhost/version | jq
curl -s --unix-socket /var/run/docker.sock http://localhost/info | jq
```

The hostname in the URL supplies the HTTP Host header. The socket selects the daemon. List running containers and inspect one by ID.

```bash
socket=/var/run/docker.sock
curl -fsS --unix-socket "$socket" http://localhost/containers/json | jq
curl -fsS --unix-socket "$socket" "http://localhost/containers/$id/json" | jq
```

The original Node.js wrapper used `http.request({ socketPath, path, method })`. To reproduce the lifecycle of `docker run` with an existing local image, POST `{"Image":"nginx:latest"}` as JSON to `/containers/create?name=nginx`, then POST to `/containers/<Id>/start` using the returned ID. Start can succeed with an empty 204 body. Check status before parsing JSON. Socket access gives broad control over the host.

The Kubernetes analogy has limits. Kubelet can use a different runtime via CRI. The scheduler compares requests with node allocatable resources and existing commitments. CPU requests also influence runtime shares under contention. CPU limits can throttle a container and memory limits can lead to an OOM kill.
