#!/bin/sh
# ws-size — resize this workspace pod in place.
#   ws-size                         show current size and memory use
#   ws-size --cpu 1 --mem 6Gi [--mem-limit 8Gi]
body=""; while [ $# -gt 0 ]; do case "$1" in
  --cpu) body="$body\"cpu\":\"$2\","; shift 2;; --mem) body="$body\"mem\":\"$2\","; shift 2;;
  --mem-limit) body="$body\"memLimit\":\"$2\","; shift 2;; *) echo "usage: ws-size [--cpu N] [--mem 6Gi] [--mem-limit 8Gi]"; exit 2;; esac; done
used=$(( $(cat /sys/fs/cgroup/memory.current) / 1048576 )); peak=$(( $(cat /sys/fs/cgroup/memory.peak) / 1048576 ))
if [ -z "$body" ]; then
  curl -s -H "Authorization: Bearer $ADAPTER_KEY" "$ROUTER_URL/v1/workspaces/$WORKSPACE_ID/size"; echo; echo "memory used now ${used}Mi, peak ${peak}Mi"; exit 0
fi
curl -s -X POST -H "Authorization: Bearer $ADAPTER_KEY" -H 'content-type: application/json' -d "{${body%,}}" "$ROUTER_URL/v1/workspaces/$WORKSPACE_ID/size"; echo
