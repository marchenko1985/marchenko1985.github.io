# How do I know Cloud Armor blocked a request before it reached Cloud Run?

I wanted to check whether Google Cloud Armor would stop a request matching its SQL injection rules before my application saw it. The useful trick was to take SQL out of the experiment. A hello-world service with no database is enough to check where the request stops.

A 403 alone wouldn't answer my question. I'd look for the load balancer log entry naming the policy, the rule priority and the action it actually took. My June 2026 notes contain the setup and expected responses. I didn't keep a request log that would establish which signatures fired.

## What changed coming from Cloudflare

With [Cloudflare's usual DNS setup](https://developers.cloudflare.com/dns/proxy-status/), I start by checking whether the hostname is proxied. A DNS-only record points clients straight at the origin. With proxying enabled, HTTP traffic goes through Cloudflare, where the [managed rulesets](https://developers.cloudflare.com/waf/managed-rules/) available and enabled for the zone determine what gets inspected.

With Cloud Armor I start by following the URL map to the **backend service**. That's where the security policy goes in this design. The name is confusing because there are two services involved.

```text
Client → global external Application Load Balancer
         → URL map selects a backend service
           → Cloud Armor policy allows or denies
             → regional serverless network endpoint group (NEG)
               → Cloud Run service
```

That distinction matters if the same hostname serves two apps. If the URL map sends /api and /reports to different backend services, attaching the policy to the first doesn't protect the second. And with either provider, a client that reaches the origin directly never encounters the proxy's rules.

For Cloud Run, [internal and Cloud Load Balancing ingress](https://docs.cloud.google.com/run/docs/securing/ingress) closes the direct public route through the default run.app URL. Internal callers can still have a separate path. If I put Cloudflare in front of that setup, the Google load balancer itself remains a public entry point unless I restrict it too.

## Build a disposable test route

These Bash commands assume an authenticated gcloud CLI and a dedicated billing-enabled test project. I used an HTTP frontend in the plan to avoid waiting for a certificate. Keep this to synthetic requests with no credentials or private data. Use HTTPS for real traffic.

```bash
PROJECT=replace-with-test-project
REGION=us-central1
SVC=armor-demo
POLICY=armor-demo-policy

gcloud config set project "$PROJECT"
gcloud services enable run.googleapis.com compute.googleapis.com logging.googleapis.com

gcloud run deploy "$SVC" --region="$REGION" \
  --image=us-docker.pkg.dev/cloudrun/container/hello \
  --allow-unauthenticated --ingress=internal-and-cloud-load-balancing

gcloud compute network-endpoint-groups create "$SVC-neg" \
  --region="$REGION" --network-endpoint-type=serverless --cloud-run-service="$SVC"

gcloud compute backend-services create "$SVC-bes" \
  --global --load-balancing-scheme=EXTERNAL_MANAGED \
  --enable-logging --logging-sample-rate=1.0

gcloud compute backend-services add-backend "$SVC-bes" --global \
  --network-endpoint-group="$SVC-neg" --network-endpoint-group-region="$REGION"
```

The demo permits anonymous invocation so an IAM rejection won't obscure the result. Ingress still determines how the caller can reach it. The example enables request logging at 100% for this small test because a sampled-out request would leave me guessing.

## Give the policy a harmless control

I added a separate check to the original plan. Block a made-up path so I can check policy attachment and enforcement independently of the SQL injection detector.

```bash
gcloud compute security-policies create "$POLICY"

gcloud compute security-policies rules create 900 --security-policy="$POLICY" \
  --expression="request.path == '/armor-check'" --action=deny-403 --preview

gcloud compute security-policies rules create 1000 --security-policy="$POLICY" \
  --expression="evaluatePreconfiguredWaf('sqli-v33-stable', {'sensitivity': 1})" \
  --action=deny-403

gcloud compute backend-services update "$SVC-bes" --global --security-policy="$POLICY"

gcloud compute url-maps create "$SVC-map" --global --default-service="$SVC-bes"
gcloud compute target-http-proxies create "$SVC-proxy" --global --url-map="$SVC-map"
gcloud compute addresses create "$SVC-ip" --global
gcloud compute forwarding-rules create "$SVC-fr" --global \
  --load-balancing-scheme=EXTERNAL_MANAGED --target-http-proxy="$SVC-proxy" \
  --address="$SVC-ip" --ports=80
IP=$(gcloud compute addresses describe "$SVC-ip" --global --format='value(address)')
```

Rule 900 starts in preview. Rule 1000 uses the [preconfigured SQL injection ruleset](https://docs.cloud.google.com/armor/docs/waf-rules) from the original plan. Sensitivity 1 selects a subset of signatures. Raising it adds more signatures and can flag legitimate inputs. Lower priority numbers are evaluated first.

## Compare the same request before and after enforcement

Allow a few minutes for the frontend and policy to propagate. First establish that the root returns the hello page. Capture the response for the control path too, since the app might return a 404 for an unfamiliar path.

```bash
curl -i "http://$IP/"
curl -i "http://$IP/armor-check"
```

Check the [Cloud Armor request logs](https://docs.cloud.google.com/armor/docs/request-logging) after each pass.

```bash
gcloud logging read \
  "resource.type=\"http_load_balancer\" AND jsonPayload.enforcedSecurityPolicy.name=\"$POLICY\"" \
  --project="$PROJECT" --freshness=30m --limit=20 \
  --format='table(timestamp,httpRequest.status,jsonPayload.previewSecurityPolicy.priority,jsonPayload.enforcedSecurityPolicy.priority,jsonPayload.enforcedSecurityPolicy.outcome,jsonPayload.statusDetails,jsonPayload.enforcedSecurityPolicy.preconfiguredExprIds)'
```

Once the control request shows up under `previewSecurityPolicy` at priority 900, switch that one rule to enforcement. Wait for propagation and repeat.

```bash
gcloud compute security-policies rules update 900 --security-policy="$POLICY" --no-preview
curl -i "http://$IP/armor-check"
curl -i "http://$IP/"
```

| Request | Evidence I'd expect |
| --- | --- |
| Root before and after | The app responds normally. |
| Control in preview | Preview priority 900, with the default allow rule enforced for this harmless request. |
| Control after enforcement | HTTP 403, enforced priority 900, outcome `DENY` and status detail `denied_by_security_policy`. |
| A SQL injection rule denial on a separate request | Enforced priority 1000, outcome `DENY` and matching signature IDs in `preconfiguredExprIds`. |

The control proves only that the policy can block traffic on this route. To attribute a block to the WAF I'd need the last row. For an application I maintain, I'd start the WAF rule in preview and look for legitimate requests that match before enforcing it. I'd still use parameterized queries in the app.

## Clean up

The forwarding rule, address, policy and logging can all contribute to the bill. Removing the Cloud Run service alone leaves the frontend behind. In the same shell, after checking the active project and resource names, remove the demo in dependency order.

```bash
gcloud compute forwarding-rules delete "$SVC-fr" --global
gcloud compute target-http-proxies delete "$SVC-proxy" --global
gcloud compute url-maps delete "$SVC-map" --global
gcloud compute backend-services delete "$SVC-bes" --global
gcloud compute network-endpoint-groups delete "$SVC-neg" --region="$REGION"
gcloud compute addresses delete "$SVC-ip" --global
gcloud compute security-policies delete "$POLICY"
gcloud run services delete "$SVC" --region="$REGION"
```
