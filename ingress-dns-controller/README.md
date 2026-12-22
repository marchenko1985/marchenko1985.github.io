# Following an Ingress from a Kubernetes watch to a Cloudflare DNS record

The [shell-operator experiment](../../../2021/11/kubernetes-shell-operator-starter/README.md) let a framework deliver events to a hook. Here I tried handling the watch directly in Node. The question was how to find the right Cloudflare record again when someone deleted the Ingress.

For an Ingress named `shop` in namespace `preview`, the prototype picked the first host containing `.preview.`, created a proxied CNAME to a configured ingress endpoint and wrote the returned DNS record ID back to the Ingress. Kubernetes includes the last known object in a normal `DELETED` event, so the handler could read that ID even after a GET would return 404.

## The two API calls

The watch used `GET /apis/networking.k8s.io/v1/ingresses?watch=true`. Parse complete newline-delimited events, keeping a partial line across network chunks. This is a reconstruction of the create path with a stricter hostname check. The clients below take already authenticated requests and return parsed JSON.

```js
async function added(ingress, { zone, target, cloudflare, kube }) {
  const { name, namespace, annotations } = ingress.metadata;
  if (annotations?.cloudflare) return;
  const suffix = "." + namespace + ".example.org";
  const host = ingress.spec.rules?.find(r => r.host?.endsWith(suffix))?.host;
  if (!host) return;

  const dns = await cloudflare.post("/zones/" + zone + "/dns_records", {
    type: "CNAME", name: host, content: target, proxied: true, ttl: 1
  });
  if (!dns.success || !dns.result?.id) throw Error("DNS creation failed");

  const path = "/apis/networking.k8s.io/v1/namespaces/" + namespace +
               "/ingresses/" + name;
  await kube.patch(path, {
    metadata: { annotations: { cloudflare: dns.result.id } }
  }, "application/merge-patch+json");
}
```

Cloudflare's base URL is `https://api.cloudflare.com/client/v4`. The deletion path used `DELETE /zones/{zone}/dns_records/{id}`. The archived wiring dropped the configured CNAME target when constructing the add handler. Pass it through explicitly as above. The modify handler was empty, so changing hosts was unfinished.

## What breaks after a restart?

The annotation is a convenient lookup hint. It is unsafe as authorization to delete a record. A user who can edit an Ingress can change its annotations. Restrict eligible namespaces and zones, and verify ownership against controller-managed state keyed by the Ingress UID before updating or deleting anything.

I would test these failures before using the idea again.

- DNS creation succeeds and the annotation patch fails. On retry, look up a record carrying the expected ownership marker before creating another. A matching hostname alone could belong to somebody else.
- The controller is offline during deletion. Add a finalizer **before** creating external state. Reconcile on `deletionTimestamp`, clean up the owned record and remove the finalizer. Waiting for `DELETED` at this point would deadlock deletion.
- The watch disconnects. List the current objects, reconcile them and watch from the list's `resourceVersion`. Resume from the last processed version on reconnect. Relist on HTTP 410.
- A second host appears or the original host changes. Compare the desired set with owned records. The original first-match shortcut missed both cases.

The prototype demonstrated the handoff between two APIs. For ordinary Ingress DNS synchronization I would check [ExternalDNS](https://github.com/kubernetes-sigs/external-dns) before maintaining this lifecycle myself.
