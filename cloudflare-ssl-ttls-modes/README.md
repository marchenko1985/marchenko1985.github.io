# What Cloudflare validates between the browser, edge and nginx

I ran nginx on a VM behind a proxied Cloudflare hostname. The browser showed a valid certificate even when the origin could not prove its identity. The browser and nginx negotiate separate connections with Cloudflare.

```mermaid
flowchart LR
  browser[Browser] -->|Edge certificate| cf[Cloudflare]
  cf -->|Origin connection| nginx[nginx]
```

| Mode tested | Edge to origin for an HTTPS request |
| --- | --- |
| Off | HTTPS disabled in this historical configuration |
| Flexible | HTTP, with no TLS on this leg |
| Full | TLS without verifying the origin certificate |
| Full (strict) | TLS with certificate chain, validity and hostname checks |

![Flexible mode in the original dashboard](flexible.png)

The plain HTTP origin worked with Flexible. Redirecting all HTTP requests to HTTPS there can cause a redirect loop. With a self-signed origin certificate Full worked, but switching to strict validation produced **526 Invalid SSL certificate**.

![Cloudflare rejects the untrusted origin](invalid_certificate.png)

## Give the origin a certificate

A publicly trusted certificate such as one issued by Let’s Encrypt works for both direct clients and Cloudflare. Cloudflare Origin CA certificates are intended for the proxied leg. My long-lived Origin CA certificate was a separate option. Browsers normally do not trust that CA.

![Selecting the origin hostnames and validity](create_certificate.png)

The dashboard offered to generate a key or accept a CSR. With the CSR workflow the private key stays on the server. Include the actual origin hostnames as subject alternative names. Install the issued certificate with the matching key, then check the nginx configuration before reloading.

```nginx
listen 443 ssl;
server_name notes.example.org;
ssl_certificate /etc/nginx/tls/origin.pem;
ssl_certificate_key /etc/nginx/tls/origin.key;
```

```bash
sudo nginx -t && sudo systemctl reload nginx
```

Check any per-host overrides as well as the zone default. Strict TLS authenticates the origin to Cloudflare. It does not require visitors to come through Cloudflare. Limit direct access at the network layer and validate requests for the intended application.

## Check each hostname before switching to strict

My migration script started with proxied DNS records. Several names pointed at one ingress IP. A TCP check on port 443 could be cached by IP, but reusing its result as proof of a valid certificate for every name would miss a broken virtual host.

Here is the per-host check reconstructed for PowerShell 7 on macOS or Linux. Replace the example address with the actual origin address. For a Cloudflare Origin CA certificate, save the matching [Origin CA root](https://developers.cloudflare.com/ssl/origin-configuration/origin-ca/) as ca.pem. For a publicly trusted certificate omit `--cacert ./ca.pem` to use curl's normal trust store.

```powershell
$dnsName = 'notes.example.org'
$origin = '192.0.2.10'
curl --noproxy '*' --resolve "${dnsName}:443:${origin}" --cacert ./ca.pem --connect-timeout 2 --max-time 5 --silent --show-error --dump-header - --output /dev/null "https://$dnsName/"
if ($LASTEXITCODE) { throw "Origin check failed for $dnsName" }
```

The URL keeps the hostname for TLS and HTTP routing while curl connects directly to the supplied IP. Run this from a network already allowed to reach the origin. On a local TLS server the matching name returned 200 and a second name on the same IP failed with curl error 60. An HTTP error such as 404 can still pass the TLS check. Inspect the status and Location header before following redirects, since a second hostname could take the check back through Cloudflare.

The original automation also listed Page Rules by priority. Check the effective SSL mode for each hostname before changing the zone default. A more specific override can leave a host on Flexible even after its certificate is ready.

## Access policy

For a private hostname I also configured an identity provider and a Cloudflare Access allow policy. The login prompt appears before forwarding authorized requests.

![Access application policy](access_rule.png)

![Sign-in prompt on the protected hostname](access_in_action.png)

See the [Kubernetes ingress experiment](../ingres-cloudflare-access/README.md) for the certificate and authentication checks at the cluster boundary.
