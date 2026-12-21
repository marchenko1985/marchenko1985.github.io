# Transfer a Docker image over SSH without a registry

For a one-off deployment I only need the tagged image on the other Docker daemon. In Bash I can stream the archive straight into it.

```bash
set -o pipefail
image=myapp:demo
docker image inspect "$image" --format '{{.Os}}/{{.Architecture}} {{.Id}}'
docker image save "$image" | gzip -1 | ssh user@server 'docker image load'
ssh user@server 'docker image inspect myapp:demo --format "{{.Os}}/{{.Architecture}} {{.Id}}"'
```

Docker can read the compressed archive directly. The remote user needs Docker access. If the link is fast, skip `gzip`. If the transfer needs to be resumable, save the compressed stream to a file and transfer it with `rsync --partial` instead.

Compare the IDs for the same single-platform build. A successful load does not guarantee the server can run the image. When building on an ARM Mac for an AMD64 server, [choose the platform at build time](../../../2025/06/docker-buildx/README.md) and load it into the local image store first.

Use `save` and `load` for an image with its layers and tags. Neither transfers the contents of mounted volumes or replaces a running container. I checked the compressed pipeline locally with a Linux AMD64 image. The SSH hop depends on the remote setup.
