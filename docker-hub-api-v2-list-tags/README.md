# List all public Docker Hub image tags across pages

The first page of `grafana/grafana` tags stopped at 100 entries. Follow `next` until it is null. Public repositories can be queried without putting a Docker password in the script.

```bash
url='https://hub.docker.com/v2/namespaces/grafana/repositories/grafana/tags?page_size=100'
while [ -n "$url" ]; do
  page=$(curl -fsS "$url") || exit 1
  printf '%s\n' "$page" | jq -r '.results[].name' || exit 1
  url=$(printf '%s\n' "$page" | jq -r '.next // empty') || exit 1
done
```

For the official nginx image use namespace `library` and repository `nginx`. Tags can move. Record a digest if the goal is to reproduce a build.
