# Claude Code agents in GKE Autopilot

One small Node service on top of GKE Autopilot is enough to let anyone in a team chat with Claude Code running in the cloud next to a repo, see the running app, and to let automations fire a prompt and forget about it. A chat costs about $0.017 per hour while agent is only talking and editing files, and nothing but disk when it sleeps.

I did run it for a day in December 2026 with a small Angular site and a big Rails app, then tore it down. This note and files next to it should be enough to bring it back.

> Files here are cleaned up copies: names are replaced, leftovers removed, two Dockerfiles merged into one. Images build and both servers start and answer locally, but this exact copy was not deployed to a cluster. Project specific setup of the Rails app is described, not included.

```mermaid
flowchart TD
  user([Teammate in a browser]) -->|chat| webui[Open WebUI]
  user -->|preview link| lb[Load balancer]
  auto([Webhook, cron, curl]) -->|POST /v1/jobs| router

  webui --> router[Router]
  lb --> router

  subgraph pods[" "]
    chat["Chat pod<br/>Deployment + disk"]
    job["Job pod<br/>no disk"]
  end
  router -->|one per chat| chat
  router -->|one per prompt| job

  pods --> tc[TeamClaude]
  pods --> db[("Postgres, Redis,<br/>Elasticsearch")]
  pods --> gh[GitHub]
  tc --> api[Claude API]

  linkStyle default stroke:#8993a5,stroke-width:1.5px
  classDef people fill:#e8ecf2,stroke:#8993a5,color:#1f2937
  classDef service fill:#dbeafe,stroke:#5b8fd6,color:#1f2937
  classDef core fill:#1859a2,stroke:#1859a2,color:#ffffff,font-weight:bold
  classDef pod fill:#d8f0e0,stroke:#4f9d6d,color:#1f2937
  classDef outside fill:#fdebd3,stroke:#d49a4a,color:#1f2937
  style pods fill:#eef7f1,stroke:#4f9d6d,stroke-dasharray:4 3,color:#1f2937
  class user,auto people
  class webui,lb,tc,db service
  class router core
  class chat,job pod
  class gh,api outside
```

- **router** - the only thing written from scratch, pretends to be OpenAI api for Open WebUI, creates pods, proxies chats and previews, puts idle pods to sleep, runs jobs
- **adapter** - tiny server inside of a chat pod, turns chat completions into Claude Agent SDK session
- **teamclaude** - holds Claude login, so pods have no credentials, just an url and a key

Why Autopilot: no node pools to care about, you pay for pod requests per second, and pod can be resized in place without restart

## Cluster

```bash
export PROJECT=my-project REGION=europe-west4
export IMAGES=$REGION-docker.pkg.dev/$PROJECT/adk-images
export KUBECONFIG=$PWD/kubeconfig # 👈 otherwise get-credentials will switch context in your ~/.kube/config

gcloud services enable container.googleapis.com artifactregistry.googleapis.com --project $PROJECT
gcloud container clusters create-auto adk --region $REGION --project $PROJECT --release-channel regular # ~5 min
gcloud container clusters get-credentials adk --region $REGION --project $PROJECT
gcloud artifacts repositories create adk-images --repository-format docker --location $REGION --project $PROJECT
gcloud auth configure-docker $REGION-docker.pkg.dev

kubectl create ns adk-system # teamclaude, open webui
kubectl create ns adk-ws     # router, chats, jobs
```

> Keep images in registry of the same project, that way GKE streams them: 520MB image was pulled in 1.6s, whereas 1.1GB one from registry of another project took 72s

## TeamClaude

[teamclaude](https://www.npmjs.com/package/@karpeleslab/teamclaude) can juggle many accounts, but even with a single one it is worth having, because it deals with login and token refresh, and pods need only env variables

```bash
ADMIN_KEY=tc-$(openssl rand -hex 32)
CLIENT_KEY=tc-$(openssl rand -hex 32)

cat > teamclaude.json <<JSON
{
  "proxy": {
    "host": "0.0.0.0",
    "port": 3456,
    "trustLoopback": false,
    "apiKey": "$ADMIN_KEY",
    "clientKeys": [{ "name": "workspaces", "key": "$CLIENT_KEY", "scope": "inference" }],
    "sessionDetail": true
  },
  "upstream": "https://api.anthropic.com",
  "switchThreshold": 0.98,
  "distributeSessions": true,
  "persistSessionAffinity": true,
  "defaultClientMode": "base-url",
  "allowExtraUsage": false,
  "accounts": []
}
JSON

kubectl -n adk-system create secret generic teamclaude-seed --from-file=teamclaude.json
kubectl -n adk-ws create secret generic teamclaude-client \
  --from-literal=key="$CLIENT_KEY" --from-literal=header="x-api-key: $CLIENT_KEY"

kubectl apply -f teamclaude.yaml

# once, by hand: open printed url, paste code back
kubectl -n adk-system exec -it deploy/teamclaude -c teamclaude -- teamclaude login --token --name personal
```

Manifest is in [teamclaude.yaml](teamclaude.yaml), version 1.1.34 is pinned there.

From now on any pod with following variables has working `claude`:

```bash
ANTHROPIC_BASE_URL=http://teamclaude.adk-system.svc.cluster.local:3456
ANTHROPIC_API_KEY=<client key>
ANTHROPIC_CUSTOM_HEADERS="x-api-key: <client key>"
```

Give every automation its own client key and you will have usage tracking for free

> Teamclaude exits when it has no accounts, so there is nothing to `exec` into for a login, that's why there is that ugly `while true` loop

Before that I had 1.1.32 on a small VM with two accounts, few things worth knowing:

- `distributeSessions` spreads new conversations between accounts, four parallel ones went two and two. But in both conversations I looked at, first turn went to one account and the rest to another, so prompt cache was lost once. With it turned off all four turns stayed on the same account
- `switchThreshold` is a hard stop when all accounts are above it. At 0.98 long task died with `429 No account can serve this request`, even though there were few percents left. There is `holdSeconds` to wait for a reset instead, did not try it
- `systemctl is-active` is not readiness, request right after restart got 502 from nginx in front of it
- removed client key gets 401 after reload, others keep working. Key with `inference` scope can not read status, gets 403
- login survives restart and reboot, forced token refresh works. Have not seen it refresh on its own, experiment was too short

The only alternative I tried is [claude-rotate](https://github.com/doxaras/claude-rotate) (commit `ebca191`). It works with the same variables, but has one active account at a time, does not refresh tokens, and any client key can read stats of everyone. Simpler, but for something unattended I would take TeamClaude

> TeamClaude is [meant for one person](https://github.com/KarpelesLab/teamclaude/blob/master/docs/compliance.md) and their own accounts, it is not for sharing a subscription with a team. For a team use API access or a plan made for that

## Workspace image and adapter

Save as `Dockerfile`:

```dockerfile
# workspace image: Claude Code + git + gh + chat adapter
FROM node:24-slim
RUN apt-get update && apt-get install -y --no-install-recommends git gh ca-certificates curl jq procps \
 && rm -rf /var/lib/apt/lists/*
RUN npm install -g @anthropic-ai/claude-code
COPY adapter.mjs.txt /opt/adk-adapter/adapter.mjs
RUN cd /opt/adk-adapter && npm init -y >/dev/null && npm install --omit=dev @anthropic-ai/claude-agent-sdk@0.3.332
COPY ws-size.sh /usr/local/bin/ws-size
RUN chmod +x /usr/local/bin/ws-size
# HOME lives on the volume so ~/.claude sessions survive pod deletion
ENV HOME=/work/home CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 DISABLE_AUTOUPDATER=1
USER node
WORKDIR /work
CMD ["node", "/opt/adk-adapter/adapter.mjs"]
```

Claude Code was 2.1.337 at that time.

Adapter is in [adapter.mjs.txt](adapter.mjs.txt), `run` is where chat message becomes a `query` call of the SDK with `resume`.

One Open WebUI chat is one Claude session, mapping is stored on disk together with `~/.claude`, so conversation survives pod restarts

Agent resizes its own pod with [ws-size.sh](ws-size.sh), like `ws-size --cpu 1 --mem 6Gi --mem-limit 8Gi`

## Router

Code is in [router.mjs.txt](router.mjs.txt), no dependencies, places to look at:

- `manifests` - everything about chat pod
- `ensureWorkspace` - create, wake up, wait until ready
- `resize` and `housekeeping` - shrink and sleep
- `jobManifest` and `RUN` - unattended jobs

Permissions, environments (repo, image, sizes, how to start an app) and preview load balancer are in [router.yaml](router.yaml)

Save as `Dockerfile.router`:

```dockerfile
FROM node:24-slim
COPY router.mjs.txt /app/router.mjs
USER node
CMD ["node", "/app/router.mjs"]
```

```bash
docker buildx build --platform linux/amd64 -t $IMAGES/workspace:v1 --push .
docker buildx build --platform linux/amd64 -t $IMAGES/router:v1 -f Dockerfile.router --push .

ROUTER_KEY=$(openssl rand -hex 24)
kubectl -n adk-ws create secret generic router --from-literal=key="$ROUTER_KEY"
kubectl -n adk-ws create secret generic chat-adapter --from-literal=key="$(openssl rand -hex 24)"
kubectl -n adk-system create secret generic open-webui \
  --from-literal=router-key="$ROUTER_KEY" --from-literal=secret="$(openssl rand -hex 32)"

# github identity of a bot, used when there is no secret for a user
kubectl -n adk-ws create secret generic gh-id-bot \
  --from-literal=token="<GITHUB_TOKEN>" --from-literal=name="My Bot" --from-literal=email="bot@example.com"

# and of a user, secret name is a hash of email he has in Open WebUI
kubectl -n adk-ws create secret generic gh-id-$(printf '%s' me@example.com | shasum -a 256 | cut -c1-10) \
  --from-literal=token="$(gh auth token)" --from-literal=name="Me" --from-literal=email="me@example.com"

kubectl apply -f router.yaml # 👈 put your images there
kubectl -n adk-ws get svc preview -w # wait for external ip, put it to PREVIEW_DOMAIN and apply once again
```

Chat UI is in [open-webui.yaml](open-webui.yaml), Open WebUI v0.13.4

```bash
kubectl apply -f open-webui.yaml
kubectl -n adk-system port-forward svc/open-webui 3000:80
```

Open http://localhost:3000, first registered user becomes an admin, make models visible to everyone, pick `website` in place of a model and say hi, in ~30 seconds you are talking to an agent 🎉

Few things happening inside which are easy to forget:

- **previews** - `chat-<hash>.203.0.113.10.sslip.io` always resolves to `203.0.113.10`, so no dns is needed, router looks at `Host` header and proxies to the pod, websockets included, so live reload works. There is no auth at all, only unguessable names, do not forget to put something in front
- **sizing** - pod starts with 250m/1Gi, system prompt tells agent to call `ws-size` before heavy things, and it does so without reminders. After 5 minutes of silence router shrinks pod back, after 30 scales it to zero, next message wakes it up
- **keys** - pod knows only its own key, hmac of its name, so agent in one chat can not resize or prompt another one
- **git** - author is set via `GIT_AUTHOR_*` and `GIT_COMMITTER_*`, they win over anything agent might do with `git config`, and for a bot there is a hook adding `Co-authored-by`

## Fire and forget jobs

Same router, Kubernetes Job without disk which runs `claude -p`

```bash
kubectl -n adk-ws port-forward svc/router 8080:8080

curl -s -X POST localhost:8080/v1/jobs -H "Authorization: Bearer $ROUTER_KEY" -d '{
  "prompt": "Review last commit, reply with a list of problems",
  "env": "website",
  "ref": "main",
  "requester": "me@example.com",
  "callback": "https://example.com/hook"
}'
# {"id":"job-1f2e3d4c","state":"pending","identity":"user",...}

curl -s localhost:8080/v1/jobs/job-1f2e3d4c -H "Authorization: Bearer $ROUTER_KEY" | jq '{state, result, costUsd, turns}'
```

Any automation is just a webhook or cron calling this endpoint

If a job starts background agents or runs for long, read [Run a long Claude Code task unattended in GitHub Actions](../claude-code-unattended-github-actions/README.md) first

For something really big, like a test suite, there are indexed jobs, each pod takes its own part:

```yaml
spec:
  completionMode: Indexed # 👈 pod gets JOB_COMPLETION_INDEX
  completions: 12
  parallelism: 12
  backoffLimitPerIndex: 0
```

58k of rspec examples in 12 pods with 4 workers each, 35-55 minutes per pod

## App with a database

Postgres and friends are shared and always running, every chat gets its own database, copied from a seeded one, takes about a second

```bash
psql "$PGURL/postgres" -v ON_ERROR_STOP=1 \
  -c "select pg_advisory_lock(4242)" \
  -c "select pg_terminate_backend(pid) from pg_stat_activity where datname='app_template' and pid<>pg_backend_pid()" \
  -c "create database \"$DB\" template app_template" \
  -c "select pg_advisory_unlock(4242)"
```

> Template can not have active connections, that's why we are killing them, and lock is there because two chats might start at once

For throwaway data postgres can be started like so:

```yaml
args: ["-c", "max_connections=1000", "-c", "fsync=off", "-c", "synchronous_commit=off", "-c", "full_page_writes=off", "-c", "shared_buffers=512MB"]
```

Redis is even simpler, start it with `--databases 128` and pick a number by hash of a chat name (collisions are possible, which is fine for now). For Elasticsearch use index prefix and `_reindex`

All that lives in `web-setup.sh` baked into project image (workspace image plus ruby, psql, etc), which router runs as init container, see `setup` in `ENVIRONMENTS`. It runs on each wake up, so must be idempotent: clone if there is no repo, create database if there is none, install dependencies, migrate

## Numbers

December 2026, europe-west4, on demand, roughly $0.0445 per vCPU and $0.0049 per GiB an hour, spot is about three times cheaper

| what                       | cpu / memory | $ per hour              |
| -------------------------- | ------------ | ----------------------- |
| chat, talking and editing  | 0.25 / 1Gi   | 0.017                   |
| rails app running          | 1 / 2Gi      | 0.055                   |
| angular dev server         | 1 / 6Gi      | 0.08                    |
| rspec                      | 2 / 4Gi      | 0.11                    |
| test suite pod             | 4 / 12Gi     | 0.24                    |
| sleeping chat              | disk only    | ~$0.11 per GiB a month  |
| everything always running  |              | 0.18, ~$130 a month     |

Whole day of experiments, including that test suite, was $5.45, estimate was $5-6. Cluster fee is covered by free tier credit for one cluster, Cloud Monitoring was 8% of the bill, keep an eye on it

| what                               | time          |
| ---------------------------------- | ------------- |
| new chat, small repo               | ~30s          |
| new chat, big rails app            | 2m 15s        |
| wake up, small repo                | 24s           |
| wake up, big rails app             | 79s           |
| resize                             | 0.5s          |
| job without repo                   | 14s           |
| 10 jobs at once                    | 32s for all   |
| pod when new machine is needed     | +2 min        |

## Notes

Autopilot:

- raise quotas before anything big: `CPUS_ALL_REGIONS` (was 32), `SSD_TOTAL_GB` (500, each node has 100GB boot disk), `IN_USE_ADDRESSES` (8, each node has public ip). After failed scale up it waits ~30 minutes before next attempt, even if quota is already raised
- never run bare pods, mine was preempted by system pod and nobody recreated it, use Deployment with 0/1 replicas
- billing is by requests, so request is steady usage and limit is a peak. But under memory pressure pod which is most above its request will be evicted
- memory must be between 1 and 6.5 GiB per vCPU, otherwise requests are silently changed
- disks are zonal, sleeping chat wakes up only in the same zone
- no privileged pods, so no docker in docker

Resize:

- resize is `kubectl patch pod $POD --subresource resize --type json -p '[{"op":"replace","path":"/spec/containers/0/resources/requests/cpu","value":"1"}]'`, needs `pods/resize` permission
- `Deferred` is not an error, node is full at the moment, kubelet will apply it later on its own
- memory limit can not go below current usage, and page cache counts, so after stopping dev server shrink may be refused, router retries with a higher limit

Claude and git:

- do not install claude code with `--ignore-scripts`, native binary comes from postinstall
- native binary segfaults under emulation, so do not try to run `claude --version` while building amd64 image on arm mac
- disable title, tags, follow up and other generations in Open WebUI, each of them is a separate request which starts an agent
- `git clone --filter=blob:none` is fast but git will download files later on demand, so token is needed after clone as well, that's why there is credential helper reading `GH_TOKEN`
- start dev server with `setsid nohup ... &`, otherwise it dies together with agent turn

Known problems:

- router deploy cuts replies which are streaming at the moment, agent will finish its work but user won't see it
- during router deploy callback may be sent twice, old and new pods are both alive, needs a lock
- `kubectl port-forward svc/...` sticks to one pod, after deploy you are still talking to the old one
- router trusts email header from Open WebUI, so do not give router key to anyone else

## Cleanup

Order matters, load balancer and disks are created by cluster and will stay forever if cluster is deleted first

```bash
kubectl -n adk-ws delete svc preview
kubectl delete ns adk-ws adk-system
kubectl get pv # 👈 wait until empty
gcloud container clusters delete adk --region $REGION --project $PROJECT
gcloud artifacts repositories delete adk-images --location $REGION --project $PROJECT

# should be empty
gcloud compute disks list --project $PROJECT
gcloud compute forwarding-rules list --project $PROJECT
```

And do not forget to revoke teamclaude access in Claude account settings
