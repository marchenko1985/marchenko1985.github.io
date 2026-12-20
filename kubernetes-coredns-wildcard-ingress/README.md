# Resolve internal ingress hostnames through a CoreDNS rewrite

We wanted internal HTTP calls to pass through ingress for metrics and compression. The private ingress Service already had a stable DNS name. Rewriting the DNS question let multiple application hosts follow that Service without hard-coding its ClusterIP. The HTTP Host header still selects the Ingress rule.

For a cluster importing `coredns-custom` overrides, merge this key into the existing ConfigMap. Check that the import runs before the Kubernetes plugin.

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: coredns-custom
  namespace: kube-system
data:
  rewrite.override: |
    rewrite stop {
      name regex ^([^.]+)\.local\.example\.org\.$ ingress.ingress.svc.cluster.local.
      answer auto
    }
```

This matches one label under `local.example.org`. `answer auto` rewrites the returned name for the original question. Confirm that the controller Service really is `ingress` in namespace `ingress`. Back up the ConfigMap and check the mounted Corefile and reload logs. From a test pod compare the two DNS answers and then check the HTTP route.

```bash
nslookup ingress.ingress.svc.cluster.local
nslookup app.local.example.org
curl -i http://app.local.example.org/
```

The earlier file-based zone worked locally but failed in the cluster with `plugin/file: Failed to open zone`. The ConfigMap used `example.db` while the configuration used `db.example`. The deployment mounted the files at `/etc/coredns/custom`. For one fixed IP the `hosts` plugin with `fallthrough` also worked, but it needs maintenance when the IP changes.
