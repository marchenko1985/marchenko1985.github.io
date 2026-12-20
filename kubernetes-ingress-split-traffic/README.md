# Test a second backend with ingress-nginx canary routing

We wanted to try Redis inside the cluster for a few employer API pods. Changing the shared configuration would have switched every pod at once. A separate Deployment and Service let us change one variable and compare the two paths. The experiment tested routing. I did not record a verdict on Redis.

These annotations belong to the historical community ingress-nginx controller. Check controller support before adapting them.

## Route a sample

Give the second Deployment distinct labels and make sure the two Service selectors do not overlap. Copy the original Ingress with the **same host, path and class**, a **different name** and the new Service as backend. Reusing the original name overwrites the route.

```yaml
nginx.ingress.kubernetes.io/canary: "true" # enables traffic split
nginx.ingress.kubernetes.io/canary-weight: "5" # send 5% of traffic to this ingress
```

Put these keys under `metadata.annotations`. The weight is an approximate share of requests. It does not keep a user on one backend. In the [two-nginx demonstration](split.yaml) the weight is 50 and each server returns a different page. Adapt the class, hosts and TLS secrets in a test namespace. Send repeated requests and compare the responses.

## Select a test group

For the .NET migration we could opt a browser in with a cookie. Replace the weight with the cookie annotation. Send `Cookie: netcore=always` to select the canary or `netcore=never` for the primary.

```yaml
nginx.ingress.kubernetes.io/canary: "true"
nginx.ingress.kubernetes.io/canary-by-cookie: "netcore"
```

For server-rendered pages we routed selected crawler user agents to another service. Single quotes keep the regular expression valid YAML. For an exact match, use `canary-by-header-value` instead of the pattern.

```yaml
nginx.ingress.kubernetes.io/canary: "true"
nginx.ingress.kubernetes.io/canary-by-header: "User-Agent"
nginx.ingress.kubernetes.io/canary-by-header-pattern: '.*(Googlebot|AdsBot|mactemp).*'
```

Headers and cookies are client-controlled. Use them for routing only. When combining rules, header selection takes precedence over cookie selection, then weight.

## Measure and roll back

Our controller exposed a `canary` label on the response histogram. Compare request rates over the same interval and check error rates and latency separately.

```promql
sum(rate(nginx_ingress_controller_response_size_count{host="a.example.org",canary=""}[2m]))

sum(rate(nginx_ingress_controller_response_size_count{host="a.example.org",canary!=""}[2m]))
```

Remove the canary Ingress first and verify the primary handles all requests before retiring the temporary Service, Deployment and configuration.
