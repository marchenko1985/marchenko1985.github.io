# Build and publish one Docker tag for AMD64 and ARM64

On an Apple Silicon Mac I kept encountering images built only for AMD64. I used a tiny nginx image to separate platform selection from application problems. Put `index.html` next to this Dockerfile.

```dockerfile
FROM nginx:alpine
COPY index.html /usr/share/nginx/html/index.html
```

## Test one architecture locally

```bash
docker build -t mactemp:native .
docker buildx build --platform linux/amd64 --load -t mactemp:amd64 .
docker image inspect mactemp:native mactemp:amd64 --format '{{.Os}}/{{.Architecture}}'
```

The first build uses the default platform. The second explicitly loads one AMD64 image into the local store. Running it on ARM may need emulation.

## Publish both variants together

Pushing two independent builds under the same tag replaces the first reference. Instead, push a multi-platform index. After logging in to your registry, substitute your own repository below.

```bash
docker buildx create --name mactemp --driver docker-container --use
docker buildx inspect --bootstrap
image=registry.example.org/demo/mactemp:1
docker buildx build --platform linux/amd64,linux/arm64 --push -t "$image" .
docker buildx imagetools inspect "$image"
```

Look for both Linux platforms in the registry output. Docker selects the matching manifest on pull. The platforms shown by `buildx inspect` describe builder capabilities. The build command chooses the outputs. A base image must support each target, and foreign `RUN` steps may require emulation or a native builder node.

In GitHub Actions I used registry login and Buildx setup followed by the same build command. With `docker/build-push-action` the corresponding inputs are `platforms: linux/amd64,linux/arm64`, `push: true` and `tags`.

Use `docker buildx ls` to find the active builder and `docker buildx du` to inspect cache usage. Remove a disposable builder with `docker buildx rm mactemp` when finished. This can discard its cache.
