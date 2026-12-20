# Kubernetes Ingress Path Override

Suppose we have an old website and page by page rewriting it to something new

- We have some project `demo.marchenko1985.github.io`
- It has few endpoints:
  - `/`
  - `/about/`
  - `/about/company/`
  - `/contacts/`

Lets deploy `old.yml` (simple deployment, nothing special)

[Full example `old.yml`](old.yml)

And check it inside our cluster

```bash
kubectl apply -f old.yml

kubectl get po -l app=old

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/
# HOME OLD

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/
# ABOUT OLD

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/company/
# ABOUT COMPANY OLD

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/contacts/
# CONTACTS OLD
```

Ingress allows us to override upstream services by url prefix

Lets imagine that our new version of web site has only "about" page ready

Deploy `new.yml` (once again nothing fancy, usual deployment, BUT, it has the same domain as in `old.yml`, and path is changed from `/` to `/about`)

[Full example `new.yml`](new.yml)

```bash
kubectl apply -f new.yml

kubectl get po -l app=new

kubectl get ing | grep -E "old|new"

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/
# HOME OLD <- still served by old service

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/
# ABOUT NEW <- served by new service

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/company/
# ABOUT COMPANY NEW <- served by new service

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/contacts/
# CONTACTS OLD <- still served by old service
```

If we do not want to serve all about sub routes, but only about page, for that we may change path type to exact, more details about this setting can be found here https://kubernetes.io/docs/concepts/services-networking/ingress/#path-types

Lets deploy next variation `new2.yml`

[Full example `new2.yml`](new2.yml)

```bash
kubectl apply -f new.yml

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/
# HOME OLD <- still served by old service, ok

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/
# ABOUT NEW <- served by new service, what we want

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/company/
# ABOUT COMPANY OLD <- what we wanted, only concrete endpoint is served by new service

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/contacts/
# CONTACTS OLD <- still served by old service
```

Note that if we delete this new ingress, requests will still work and will be served by old implementation

```bash
kubectl delete ing,svc,deployment new

curl --resolve demo.marchenko1985.github.io:80:20.13.179.68 http://demo.marchenko1985.github.io/about/
# ABOUT OLD <- expected, we have removed new.yml which did override that
```

To cleanup everything

```bash
kubectl delete ing,svc,deployment old
```

## Ingress to AWS S3

Here is how we can create something similar to AWS S3 static site with help of Ingress, but even more, we are going to serve single file on main domain

`s3.yml`

```yaml
# Note: our service points to another domain instead of pods
---
apiVersion: v1
kind: Service
metadata:
  name: s3
spec:
  type: ExternalName
  externalName: s3.eu-central-1.amazonaws.com
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: s3
  annotations:
    # POI: rewrite target, can use regex, simplified for demo
    nginx.ingress.kubernetes.io/rewrite-target: /static.marchenko1985.github.io/sitemap.xml
    # POI: optional, because of host S3 works we override host as well
    nginx.ingress.kubernetes.io/upstream-vhost: s3.eu-central-1.amazonaws.com
spec:
  ingressClassName: external
  rules:
    # POI: main website
    - host: marchenko1985.github.io
      http:
        paths:
          - backend:
              service:
                name: s3
                port:
                  number: 80
            # POI: we want to serve only this path
            path: /sitemap.xml
            pathType: ImplementationSpecific
```

## Ingress to external service

Also we may configure everything in a such a way so it does not matter if for example our old site is running outside Kubernetes

[ingress external ip](https://marchenko1985.github.io/ingress-external-ip)

With all such approaches Ingress may become single entry point for everything which has its benefits, especially after tuning its [compression](https://marchenko1985.github.io/http-compression)
