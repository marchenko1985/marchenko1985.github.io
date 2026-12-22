# See what Kustomize changes before deploying anything

I started the Kustomize introduction with a Namespace. No application image, cluster or credentials were necessary to see what happened. The question was whether two environments could share the same resource and add their own ownership metadata.

Put this in namespace.yaml.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: workshop
```

Put kustomization.yaml alongside it. The original exercise used commonLabels. This version uses the labels transformer and makes the selector choice explicit.

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - namespace.yaml
labels:
  - pairs:
      app: workshop
    includeSelectors: false
commonAnnotations:
  owner: example-team
```

Run `kubectl kustomize .` or `kustomize build .`. The rendered Namespace now contains a label and an annotation. Its source file hasn't changed. The Kustomization itself isn't another resource sent to Kubernetes.

To try a second environment, move both files into a directory named base. Create a sibling directory named test and save this as test/kustomization.yaml.

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - ../base
nameSuffix: -test
commonAnnotations:
  owner: test-team
```

From the parent directory, compare `kubectl kustomize base` with `kubectl kustomize test`. I expected workshop-test. With Kustomize v5.6.0 the rendered Namespace kept the name workshop. The owner changed to test-team and the app label survived. The built-in suffix transformer skips Namespace resources. This overlay is a metadata example. Applying both outputs to one cluster would target the same Namespace. Use separate clusters or explicitly provision distinct namespaces for isolation.

Why mention selectors in an example without a Deployment? Moving the same transformation into a real application can change selectors and accidentally change which pods a Service selects. Deployment selectors are immutable. Before adopting an older commonLabels example, compare the rendered selectors and pod labels as well as resource metadata.

The original lab also illustrated apply and delete with the same -k directory. A Namespace makes a good rendering example and a risky cleanup target. Deleting it removes its namespaced resources too. Rendering is enough for this exercise.
