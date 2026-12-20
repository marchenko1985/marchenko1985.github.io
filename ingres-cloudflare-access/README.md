# Kubernetes Ingress behind Cloudflare Access

Suppose we want to cover important services (like Kubernetes dashboard) behind authentication, authorization and make everything encrypted

The easiest way will be to cover it with Cloudflare which will give us everything out of the box

In short here is how it will work:

```mermaid
flowchart TD
    user[User] -->|HTTPS| cf[Cloudflare]
    cf -->|Anonymous| google[Google]
    cf -->|Authorized HTTPS| ingress
    subgraph Kubernetes
        ingress[Ingress] --> service[Service] --> pod[Pod]
        ingress --> secret[Secret]
    end
```

Things to accomplish:

1. Communication between user and Cloudflare is encrypted by its certificates.
2. Communication between Cloudflare and Ingress is always encrypted by Origin Certificate signed and trusted by Cloudflare.
3. Ingress allows requests only from Cloudflare.
4. Access to application is possible only after authentication and authorization via configured identity provider.

## User to Cloudflare encryption

That is an easy one, all we need to do is to turn on "proxy" checkbox for desired (sub)domain.

![proxied](proxied.png)

## Allow requests only from Cloudflare

Thats also easy one, Cloudflare has [range of its IP addresses](https://www.cloudflare.com/ips/) which might be added to a ingress annotation [whitelist-source-range](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/#whitelist-source-range)

> TODO: create simple admission mutation webhook which will listen to ingress creation or updation events and inject list of addresses from config map, also it should watch for config map and if it changes - update all ingresses

## Cloudflare to Ingress encryption

Here we have four options under SSL/TLS configurations:

- Off - even not disqused
- Flexible - its when requests will be `user -(https:443)-> cloudflare -(http:80)-> origin` - technically, technically, if we are allowing requests only from a Cloudflare it might be ok, but we want encryption everywhere
- Full - now requests from cloudflare to origin will also be made over https, but Cloudflare will trust any self signed certificate
- Strict - the most interesting for us, it will be encrypted and Cloudflare will validate certificates

If we are talking about certificates for our origin there are two options:

- Create certificates with LetsEncrypt (requires cert-manager so 90 days certificates will be updated automaticaly)
- Create origin certificate from Cloudflare (will give us certificate for years, trusted by Cloudflare)

We are going to try all options here but at the end stick with Cloudflare certificate

### Flexible

Our starting poing, it wont have encryption between Cloudflare and origin but will be used for all further deployments

**flexible.yml**

`flexible.yml`

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: flexible
  labels:
    app: flexible
spec:
  replicas: 1
  selector:
    matchLabels:
      app: flexible
  template:
    metadata:
      labels:
        app: flexible
    spec:
      containers:
        - name: flexible
          image: nginx:alpine
          ports:
            - name: flexible
              containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: flexible
spec:
  type: ClusterIP
  selector:
    app: flexible
  ports:
    - name: flexible
      protocol: TCP
      port: 80
      targetPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: flexible
  annotations:
    # ADDED
    nginx.ingress.kubernetes.io/whitelist-source-range: 173.245.48.0/20, 103.21.244.0/22, 103.22.200.0/22, 103.31.4.0/22, 141.101.64.0/18, 108.162.192.0/18, 190.93.240.0/20, 188.114.96.0/20, 197.234.240.0/22, 198.41.128.0/17, 162.158.0.0/15, 104.16.0.0/13, 104.24.0.0/14, 172.64.0.0/13, 131.0.72.0/22, 2400:cb00::/32, 2606:4700::/32, 2803:f800::/32, 2405:b500::/32, 2405:8100::/32, 2a06:98c0::/29, 2c0f:f248::/32

spec:
  rules:
    - host: flexible.marchenko.net.ua
      http:
        paths:
          - path: /
            pathType: ImplementationSpecific
            backend:
              service:
                name: flexible
                port:
                  number: 80
```

### Full

For full we are ok to use self signed certificates, so need to create one:

```bash
openssl genrsa -out selfsigned.key 2048
openssl req -x509 \
  -new -nodes  \
  -days 10 \
  -key selfsigned.key \
  -out selfsigned.crt \
  -subj "/CN=selfsigned.marchenko.net.ua"
```

Then with help of commands copy and paste certificate and key to secret

```bash
cat selfsigned.crt | base64 | pbcopy
cat selfsigned.key | base64 | pbcopy
```

And apply following:

**selfsigned.yml**

`selfsigned.yml`

```yaml
---
apiVersion: v1
kind: Secret
metadata:
  name: selfsigned-tls
type: kubernetes.io/tls
data:
  # cat selfsigned.crt | base64
  tls.crt: <BASE64_TLS_CRT>
  # cat selfsigned.key | base64
  tls.key: <BASE64_TLS_KEY>
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: selfsigned
  labels:
    app: selfsigned
spec:
  replicas: 1
  selector:
    matchLabels:
      app: selfsigned
  template:
    metadata:
      labels:
        app: selfsigned
    spec:
      containers:
        - name: selfsigned
          image: nginx:alpine
          ports:
            - name: selfsigned
              containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: selfsigned
spec:
  type: ClusterIP
  selector:
    app: selfsigned
  ports:
    - name: selfsigned
      protocol: TCP
      port: 80
      targetPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: selfsigned
  annotations:
    # ADDED
    nginx.ingress.kubernetes.io/whitelist-source-range: 173.245.48.0/20, 103.21.244.0/22, 103.22.200.0/22, 103.31.4.0/22, 141.101.64.0/18, 108.162.192.0/18, 190.93.240.0/20, 188.114.96.0/20, 197.234.240.0/22, 198.41.128.0/17, 162.158.0.0/15, 104.16.0.0/13, 104.24.0.0/14, 172.64.0.0/13, 131.0.72.0/22, 2400:cb00::/32, 2606:4700::/32, 2803:f800::/32, 2405:b500::/32, 2405:8100::/32, 2a06:98c0::/29, 2c0f:f248::/32

spec:
  # ADDED
  tls:
    - hosts:
        - selfsigned.marchenko.net.ua
      secretName: selfsigned-tls

  rules:
    - host: selfsigned.marchenko.net.ua
      http:
        paths:
          - path: /
            pathType: ImplementationSpecific
            backend:
              service:
                name: selfsigned
                port:
                  number: 80
```

If for some reason something does not work check ingress logs with something like:

```bash
kubectl -n ingress logs -l name=nginx-ingress-microk8s
```

Also check what cetificate is for:

```bash
openssl x509 -in cloudflare.crt -text -noout
```

In my case I got bunch of errors complaining `local SSL certificate cf/selfsigned-key was not found. Using default certificate` because I did removed comments and make certificates in a single line, then because of a wrong secret type.

Now if you will try to connect everything should be ok:

```bash
curl -s -i -vv https://selfsigned.marchenko.net.ua
```

Buf if you will try to bypass cloudflare with help of:

```bash
curl -k -s -i --resolve selfsigned.marchenko.net.ua:443:178.20.154.97 https://selfsigned.marchenko.net.ua/
```

You will receive 403 forbidden

So we already have encryption everywhere plus connections are allowed only from Cloudflare

### Strict - Letsencrypt

For strict to work we gonna need real certificates, so here is a demo just in case it will be needed in future

**letsencrypt.yml**

`letsencrypt.yml`

```yaml
---
apiVersion: v1
kind: Secret
metadata:
  name: letsencrypt-tls
  # placeholder, will be filled in with certificates by cert-manager
type: Opaque
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: letsencrypt
  labels:
    app: letsencrypt
spec:
  replicas: 1
  selector:
    matchLabels:
      app: letsencrypt
  template:
    metadata:
      labels:
        app: letsencrypt
    spec:
      containers:
        - name: letsencrypt
          image: nginx:alpine
          ports:
            - name: letsencrypt
              containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: letsencrypt
spec:
  type: ClusterIP
  selector:
    app: letsencrypt
  ports:
    - name: letsencrypt
      protocol: TCP
      port: 80
      targetPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: letsencrypt
  annotations:
    # ADDED
    nginx.ingress.kubernetes.io/whitelist-source-range: 173.245.48.0/20, 103.21.244.0/22, 103.22.200.0/22, 103.31.4.0/22, 141.101.64.0/18, 108.162.192.0/18, 190.93.240.0/20, 188.114.96.0/20, 197.234.240.0/22, 198.41.128.0/17, 162.158.0.0/15, 104.16.0.0/13, 104.24.0.0/14, 172.64.0.0/13, 131.0.72.0/22, 2400:cb00::/32, 2606:4700::/32, 2803:f800::/32, 2405:b500::/32, 2405:8100::/32, 2a06:98c0::/29, 2c0f:f248::/32
    # ask cert-manager to create certificates for us
    cert-manager.io/cluster-issuer: 'letsencrypt'

spec:
  # ADDED
  tls:
    - hosts:
        - letsencrypt.marchenko.net.ua
      secretName: letsencrypt-tls

  rules:
    - host: letsencrypt.marchenko.net.ua
      http:
        paths:
          - path: /
            pathType: ImplementationSpecific
            backend:
              service:
                name: letsencrypt
                port:
                  number: 80
```

The check will be the same as in previous example

### Strick - Cloudflare

And now is a cool part, in Cloudflare under SSL/TLS there is an option to create certificates for your origin server which will be trusted by Cloudflare and will be signed for years

![origin](origin.png)

After creating certificate Cloudflare will create certificate and key for you, so you can follow exactly same approach as in flexible/selfsigned example

Deployment and checks are the same

## Authenticate

Navigate to [teams](https://dash.teams.cloudflare.com/) dashboard to add application and its authentication providers

There is no hidden knowledge and everything is done in just few clicks including identity providers

![applications](applications.png)

![applauncher](applauncher.png)

What is cool you can configure different rules per application/group/region/whatever

Whenever you will try open any of your apps, you will be redirected to choosen identity provider for authentication and only after redirected back to an app, and because we are not allowing bypassing Cloudflare its the same as disalowing anonymous access at all.

Also there few other cool features in Cloudflare Acess like Gateways and Tunnels which may make even crazier things
