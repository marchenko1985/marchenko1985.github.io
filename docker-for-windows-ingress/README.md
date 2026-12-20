# Route a local hostname through Docker Desktop Kubernetes on Windows

Docker Desktop exposed the ingress controller on localhost. I wanted a hostname to select a service behind it. In 2021 I installed ingress-nginx 1.0.4 using the cloud provider manifest. For a new cluster choose a maintained controller and check its class with `kubectl get ingressclass`. This test uses a class named `nginx` explicitly.

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx
  labels:
    app: nginx
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
        - name: nginx
          image: nginx:alpine
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: nginx
spec:
  type: ClusterIP
  selector:
    app: nginx
  ports:
    - protocol: TCP
      port: 80
      targetPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  labels:
    app: nginx
  name: nginx
spec:
  ingressClassName: nginx
  rules:
    - host: nginx.vcap.me
      http:
        paths:
          - backend:
              service:
                name: nginx
                port:
                  number: 80
            path: /
            pathType: ImplementationSpecific
```

Save as `demo.yaml` and apply with `kubectl apply -f demo.yaml` in the local context. I used `nginx.vcap.me` for its loopback DNS. To isolate routing from DNS, run `curl --resolve nginx.vcap.me:80:127.0.0.1 http://nginx.vcap.me/`. If the controller cannot bind the port, check what else is using it.
