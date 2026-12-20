# Seed an nginx document root with a Kubernetes init container

The init container writes `/data/index.html` and nginx reads the same file from `/usr/share/nginx/html`. The shared volume name connects the two paths. Kubernetes waits for the init container to succeed before starting nginx.

Save as `nginx.yml`.

```yaml
---
apiVersion: v1
kind: Pod
metadata:
  name: nginx
  labels:
    name: nginx
spec:
  volumes:
    - name: html
      emptyDir: {}

  # step 2: before starting app, prepare file
  initContainers:
    - name: init
      image: alpine

      # mount given volume to `/data`
      volumeMounts:
        - name: html
          mountPath: /data

      # write to mounted volume
      command:
        - sh
        - -c
        - |
          echo '<h1>HELLO WORLD</h1>' > /data/index.html

  # step 3: app
  containers:
    - name: nginx
      image: nginx:alpine

      # mount prepopulated volume
      volumeMounts:
        - name: html
          mountPath: /usr/share/nginx/html
```

Check the file before deleting the disposable pod. It should contain `<h1>HELLO WORLD</h1>`.

```bash
kubectl apply -f nginx.yml
kubectl wait --for=condition=ready pod nginx
kubectl exec nginx -- cat /usr/share/nginx/html/index.html
kubectl delete -f nginx.yml
```

An `emptyDir` survives an application container restart but disappears with the pod. Recreating the pod reruns initialization.
