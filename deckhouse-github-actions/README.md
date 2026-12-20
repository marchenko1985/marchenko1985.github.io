# deckhouse.io and github actions controller

There is [actions-runner-controller](https://github.com/actions-runner-controller/actions-runner-controller) which perfectly runs on usual clusters

But in deckhouse there is modified cert-manager which makes everything little bit harder and setup as is wont work

Long story short we going to grab given yaml files and split them into pieces

We gonna need to create self signed certificate

Before deploying webhook we need to add `caBundle` to them

At moment actual verion is [0.20.2](https://github.com/actions-runner-controller/actions-runner-controller/releases/download/v0.20.2/actions-runner-controller.yaml)

Before anything else we are going to create namespace:

**00_ns.yml**

`00_ns.yml`

```yaml
apiVersion: v1
kind: Namespace
metadata:
  labels:
    control-plane: controller-manager
  name: actions-runner-system
```

```bash
kubectl apply -f 00_ns.yml
```

Now we need certificates

**ca-config.json**

`ca-config.json`

```json
{
  "signing": {
    "default": {
      "expiry": "8760h"
    },
    "profiles": {
      "server": {
        "usages": ["signing", "key encipherment", "server auth", "client auth"],
        "expiry": "8760h"
      }
    }
  }
}
```

**ca-csr.json**

`ca-csr.json`

```json
{
  "hosts": ["cluster.local"],
  "key": {
    "algo": "rsa",
    "size": 2048
  },
  "names": [
    {
      "C": "UA",
      "L": "Kiev",
      "ST": "Kiev",
      "O": "rabota",
      "OU": "stage"
    }
  ]
}
```

Create certs

```bash
docker run -it --rm -v $pwd:/certs -w /certs --entrypoint=bash cfssl/cfssl

cfssl gencert -initca ca-csr.json | cfssljson -bare /tmp/ca

cfssl gencert \
  -ca=/tmp/ca.pem \
  -ca-key=/tmp/ca-key.pem \
  -config=ca-config.json \
  -hostname="webhook-service,webhook-service.actions-runner-system,webhook-service.actions-runner-system.svc,webhook-service.actions-runner-system.svc.cluster.local,localhost,127.0.0.1" \
  -profile=server \
  ca-csr.json | cfssljson -bare /tmp/webhook-service

cat <<EOF > 01_secret.yaml
apiVersion: v1
kind: Secret
metadata:
  name: webhook-server-cert
  namespace: actions-runner-system
type: Opaque
data:
  tls.crt: $(cat /tmp/webhook-service.pem | base64 | tr -d '\n')
  tls.key: $(cat /tmp/webhook-service-key.pem | base64 | tr -d '\n')
EOF

openssl base64 -A <"/tmp/ca.pem" > caBundle.txt
```

So now we have our `01_secret.yml` which we should apply

**01_secret.yml**

`01_secret.yml`

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: webhook-server-cert
  namespace: actions-runner-system
type: Opaque
data:
  tls.crt: <BASE64_TLS_CRT>
  tls.key: <BASE64_TLS_KEY>
```

And also we need to create secret with github identifiers and private key

```bash
kubectl apply -f 01_secret.yml

kubectl create secret generic controller-manager -n actions-runner-system --from-literal=github_app_id=123456 --from-literal=github_app_installation_id=12345678 --from-file=github_app_private_key=private-key.pem
```

Now we need to apply rest of original yaml file except webhooks (crd, rbac, deployment)

As about webhook we need to add `caBundle` to each, aka:

```yml
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingWebhookConfiguration
metadata:
  name: validating-webhook-configuration
webhooks:
  - admissionReviewVersions:
      - v1beta1
    clientConfig:
      # ADDED from caBundle.txt
      caBundle: xxxxxxxxxxxxxxxxxxxx

      service:
        name: webhook-service
        namespace: actions-runner-system
        path: /validate-actions-summerwind-dev-v1alpha1-runner
```

And finaly apply runner which should work as expected

Logs can be found here:

```bash
kubectl -n actions-runner-system logs controller-manager-5876d679c9-zjsml -c manager -f

kubectl -n actions-runner-system logs prom1-runner -c runner -f
```

Links:

- https://gist.github.com/tirumaraiselvan/b7eb1831d25dd9d59a785c11bd46c84b
- https://github.com/marcel-dempers/docker-development-youtube-series/blob/master/kubernetes/admissioncontrollers/introduction/tls/ssl_generate_self_signed.md
- https://github.com/cloudflare/cfssl/releases
