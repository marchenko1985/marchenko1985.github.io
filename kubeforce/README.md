# KubeForce checked Kubernetes objects before they were saved

I wanted a deployment with missing resource requests to fail while the author was still looking at `kubectl apply`. Checking YAML in one repository would miss a chart rendered by another pipeline. KubeForce put the check at the API server using a validating admission webhook.

The API server sends an HTTPS POST with an `AdmissionReview`. The webhook returns HTTP 200 for both decisions. The API server reads `response.allowed` and matches `response.uid` to the incoming request. A connection failure takes a separate path controlled by `failurePolicy`.

## Replay one rule before installing anything

I saved create, update and delete requests as JSON fixtures. This reduced Node example recreates two checks. Save it as `review.cjs` and pipe a fixture into `node review.cjs`. The original TypeScript server ran a sequence of checks and returned the first failure.

```js
function review({ apiVersion, kind, request }) {
  const { uid, operation, object } = request;
  const reply = (message) => ({
    apiVersion, kind,
    response: message
      ? { uid, allowed: false, status: { message } }
      : { uid, allowed: true }
  });
  if (!["CREATE", "UPDATE"].includes(operation)) return reply();
  if (!object.metadata?.labels?.app) return reply("app label is missing");

  const spec = object.spec;
  const pod = {
    Pod: spec,
    Deployment: spec?.template?.spec,
    Job: spec?.template?.spec,
    CronJob: spec?.jobTemplate?.spec?.template?.spec
  }[object.kind];

  for (const c of pod?.containers ?? []) {
    const cpu = c.resources?.requests?.cpu;
    if (!cpu) return reply(c.name + " has no CPU request");
    if (cpu.endsWith("M")) return reply(c.name + " uses M instead of m");
  }
  return reply();
}

const input = require("node:fs").readFileSync(0, "utf8");
console.log(JSON.stringify(review(JSON.parse(input))));
```

```json
{
  "apiVersion": "admission.k8s.io/v1",
  "kind": "AdmissionReview",
  "request": {
    "uid": "demo-1",
    "operation": "CREATE",
    "object": {
      "kind": "Deployment",
      "metadata": { "labels": { "app": "demo" } },
      "spec": { "template": { "spec": { "containers": [
        { "name": "web", "resources": { "requests": { "cpu": "250M" } } }
      ] } } }
    }
  }
}
```

Try changing `250M` to `250m`. The first asks for 250 million cores, the second for a quarter of a core. The fixture includes only fields the function reads. The suffix test catches a particular typo. It is no substitute for a full quantity parser.

## Scope mattered more than the individual checks

The webhook matched creates and updates of Pods, Deployments, Jobs, CronJobs and Ingresses. We checked ownership and repository annotations, probes, affinity, rolling updates and memory requests and limits. An Ingress needs metadata checks but has no containers. A Deployment's own labels and the labels on its pod template can differ. Test both the submitted workload and the Pod its controller will create.

In the experiment selecting namespaces by name didn't work as expected. I explicitly labeled a test namespace with `kubectl label namespace demo kube=force`. Here is a narrower reconstruction of the webhook registration for a service with a trusted TLS certificate. Supply a CA bundle if using a private CA and serve the review handler at the configured path.

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingWebhookConfiguration
metadata:
  name: kubeforce-demo
webhooks:
  - name: checks.example.org
    admissionReviewVersions: ["v1"]
    sideEffects: None
    timeoutSeconds: 3
    failurePolicy: Ignore
    namespaceSelector:
      matchLabels:
        kube: force
    clientConfig:
      service:
        namespace: policy
        name: kubeforce
        path: /review
    rules:
      - operations: ["CREATE", "UPDATE"]
        apiGroups: ["apps"]
        apiVersions: ["v1"]
        resources: ["deployments"]
```

For a rollout, start by returning `allowed: true` with a `warnings` array in the response. `Ignore` lets a request through if the webhook is unreachable. It still enforces an explicit denial. Keep the webhook's own namespace outside its scope so an outage cannot block its recovery.

The prototype had exceptions for a deployment tool's naming convention, system service accounts and a caller-supplied annotation. Anyone able to set that annotation could skip checks. I would keep exceptions under administrator control and test updates from platform controllers before enforcing anything.

For a single label check today I would first consider [ValidatingAdmissionPolicy](https://kubernetes.io/docs/reference/access-authn-authz/validating-admission-policy/). The useful part of the webhook experiment was being able to replay real requests locally and share rules across different object shapes.
