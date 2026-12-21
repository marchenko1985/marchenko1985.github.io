# Can Google IAP protect a web app hosted outside Google Cloud?

Yes. A teammate wanted every internal service behind Google Identity-Aware Proxy (IAP). Moving every service into Google Cloud wasn't always possible. What I wanted was the same sign-in experience someone might put in front of an app with oauth2-proxy, while keeping access policy in Google Cloud.

The useful detail is **where IAP sits**. You can enable it on the load balancer's backend service. That Google Cloud resource can point to a web server running elsewhere through an [internet network endpoint group (NEG)](https://docs.cloud.google.com/iap/docs/load-balancer-howto).

```text
Browser → https://iap-test.example.com
          Google global external Application Load Balancer
          URL map → backend service with IAP → internet NEG
                                                 ↓ HTTPS
                                  https://origin.example.net
                                  hosted outside Google Cloud
```

I found a supported configuration. I don't have a record of an end-to-end deployment, so these are the steps and acceptance tests I'd use.

## Start with the second way in

If I can still open `https://origin.example.net` and read the app, the Google sign-in page protects only one of two entrances. I'd check whether I can enforce access at the origin before spending time on the load balancer.

For this setup the origin needs a publicly resolvable name, a certificate valid for that name and an HTTPS listener reachable by Google's proxies. A private-only address needs another connectivity option, such as a hybrid NEG. For a first test I'd serve a harmless page with a recognizable marker and leave real data inaccessible.

## Point a Google backend service at the origin

Use a billing-enabled test project, an authenticated gcloud CLI and a domain whose DNS you control. The load balancer and address can incur charges. Replace the first four values below. Keep the two names separate so the backend never resolves back to the frontend.

```bash
PROJECT_ID="my-project"
ORIGIN_FQDN="origin.example.net"
PUBLIC_DOMAIN="iap-test.example.com"
TEST_USER="user@example.com"

NEG_NAME="external-origin-neg"
BACKEND_SERVICE="external-origin-backend"
IP_NAME="iap-test-ip"
URL_MAP="iap-test-url-map"
CERT_NAME="iap-test-cert"
HTTPS_PROXY="iap-test-https-proxy"
FORWARDING_RULE="iap-test-https-rule"
```

```bash
gcloud config set project "$PROJECT_ID"
gcloud services enable compute.googleapis.com iap.googleapis.com

curl -i "https://$ORIGIN_FQDN/"
curl -i "https://$ORIGIN_FQDN/" -H "Host: $PUBLIC_DOMAIN"
```

The second request keeps TLS pointed at the origin but sends the HTTP Host header the browser uses. If only the first request returns the marker, check virtual host routing. Configure the origin to accept the public name or [override Host on the backend service](https://docs.cloud.google.com/load-balancing/docs/https/setup-global-ext-https-external-backend). Check absolute redirects too. A redirect to the origin takes the browser away from IAP.

```bash
gcloud compute network-endpoint-groups create "${NEG_NAME}" \
  --network-endpoint-type=internet-fqdn-port \
  --global

gcloud compute network-endpoint-groups update "${NEG_NAME}" \
  --add-endpoint="fqdn=${ORIGIN_FQDN},port=443" \
  --global

gcloud compute backend-services create "${BACKEND_SERVICE}" \
  --protocol=HTTPS \
  --load-balancing-scheme=EXTERNAL_MANAGED \
  --global

gcloud compute backend-services add-backend "${BACKEND_SERVICE}" \
  --network-endpoint-group="${NEG_NAME}" \
  --global-network-endpoint-group \
  --global
```

The [FQDN endpoint](https://docs.cloud.google.com/load-balancing/docs/negs/internet-neg-concepts) gives the proxy a hostname for TLS SNI and certificate validation. Leave Cloud CDN disabled on this backend because it is incompatible with IAP.

## Enable IAP before opening the frontend

For users in the project's organization, use the [Google-managed OAuth client](https://docs.cloud.google.com/iap/docs/enabling-compute-howto) with gcloud.

```bash
gcloud compute backend-services update "${BACKEND_SERVICE}" \
  --global \
  --iap=enabled
```

For an outside user, including a personal Gmail account, configure a [custom OAuth client](https://docs.cloud.google.com/iap/docs/custom-oauth-configuration) instead. Set the external audience in Google Auth Platform, add test users if the app is in testing, create a web client and register this redirect URI with the actual client ID.

```text
https://iap.googleapis.com/v1/oauth/clientIds/CLIENT_ID:handleRedirect
```

Configure that client on the IAP backend through the console to keep the secret out of shell history. Whichever client handles sign-in, grant the user **IAP-Secured Web App User** on this service. Being an OAuth test user alone doesn't grant access.

```bash
gcloud iap web add-iam-policy-binding \
  --project="${PROJECT_ID}" \
  --resource-type=backend-services \
  --service="${BACKEND_SERVICE}" \
  --member="user:${TEST_USER}" \
  --role="roles/iap.httpsResourceAccessor"
```

## Check the signed assertion at the origin

Restrict ingress to the [documented proxy egress ranges](https://docs.cloud.google.com/load-balancing/docs/negs/internet-neg-concepts) where possible. Those ranges are shared. To tell which backend authorized a request, compute the expected audience from the two numeric IDs.

```bash
PROJECT_NUMBER=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
BACKEND_ID=$(gcloud compute backend-services describe "$BACKEND_SERVICE" --global --format='value(id)')
echo "/projects/$PROJECT_NUMBER/global/backendServices/$BACKEND_ID"
```

Configure that value at the app or a gateway that all requests must pass through. Follow [Google's signed header verification example](https://docs.cloud.google.com/iap/docs/signed-headers-howto). Read `X-Goog-IAP-JWT-Assertion`, verify its signature with IAP's public keys, check issuer `https://cloud.google.com/iap`, timestamps and the exact audience above. Reject missing or invalid assertions before serving protected content. Use the verified claims for identity. An email header by itself proves nothing.

## Attach the frontend, then wait for TLS

```bash
gcloud compute addresses create "${IP_NAME}" \
  --network-tier=PREMIUM \
  --ip-version=IPV4 \
  --global

LB_IP="$(
  gcloud compute addresses describe "${IP_NAME}" \
    --global \
    --format='value(address)'
)"

echo "${LB_IP}"
```

Point the A record for `$PUBLIC_DOMAIN` at the printed IP. Create the URL map, certificate, proxy and forwarding rule in that order.

```bash
gcloud compute url-maps create "${URL_MAP}" \
  --default-service="${BACKEND_SERVICE}" \
  --global

gcloud compute ssl-certificates create "${CERT_NAME}" \
  --domains="${PUBLIC_DOMAIN}"

gcloud compute target-https-proxies create "${HTTPS_PROXY}" \
  --ssl-certificates="${CERT_NAME}" \
  --url-map="${URL_MAP}" \
  --global

gcloud compute forwarding-rules create "${FORWARDING_RULE}" \
  --load-balancing-scheme=EXTERNAL_MANAGED \
  --network-tier=PREMIUM \
  --address="${IP_NAME}" \
  --target-https-proxy="${HTTPS_PROXY}" \
  --global \
  --ports=443
```

Now [check the managed certificate](https://docs.cloud.google.com/load-balancing/docs/ssl-certificates/google-managed-certs). Waiting before attaching it to the proxy can leave you waiting indefinitely. If it stays in provisioning, check DNS, including any stray AAAA record, and the port 443 forwarding rule.

```bash
gcloud compute ssl-certificates describe "${CERT_NAME}" \
  --format='yaml(name,managed.status,managed.domainStatus)'
```

## What would convince me it works?

Once the certificate is `ACTIVE`, make a browser-like request without following redirects.

```bash
curl -i -H 'Accept: text/html' "https://$PUBLIC_DOMAIN/"
```

1. With no session I expect a redirect to sign in. The response must contain no private content.
2. In a browser with the granted account I expect the marker at the public URL.
3. In a separate browser profile with an account allowed to sign in but lacking the IAM grant I expect access denied. This isolates authorization from OAuth audience restrictions.
4. Repeat both direct origin requests from the beginning. Neither should return the marker after enforcement. A network refusal or a rejection by the assertion verifier is expected.

That last test is the one I'd keep. A successful login alone would have told me very little about whether we'd actually protected the service.
