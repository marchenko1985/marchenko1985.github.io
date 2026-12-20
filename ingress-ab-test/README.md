# Sample a weighted canary rollout with ingress-nginx

For 100 independent requests at 50% weight, the expected count for B is 50 with a standard deviation of about five. Count successful responses first. A failed request or an unexpected response body disappears from the filter below.

In this experiment, two Ingress resources matched the same host and path. The second one marked service B as the canary. A weight of 50 tells the controller to send roughly half the requests to B. A single user could see either version on successive requests.

```text
                  ┌─ ~50% → ingress A → service A → pod A
request to / ─────┤
                  └─ ~50% → ingress B → service B → pod B
```

The important part of the [Kubernetes manifest](kube.yml) is the annotation pair on the second Ingress.

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/canary: "true"
    nginx.ingress.kubernetes.io/canary-weight: "50"
```

The two backends return pages labeled A and B. To sample the split without changing DNS, set `INGRESS_IP` to your controller's address and use the host from both rules. The example assumes an ingress-nginx controller watching the `external` class.

```bash
host=nginx-ab.marchenko1985.github.io
for i in {1..100}; do
  curl -fsS --resolve "$host:80:${INGRESS_IP:?Set INGRESS_IP first}" "http://$host/" |
    grep -xE 'A|B'
done | sort | uniq -c
```

[Original ingress-nginx A/B testing walkthrough](https://www.civo.com/learn/a-b-testing-using-the-nginx-kubernetes-ingress-controller)
