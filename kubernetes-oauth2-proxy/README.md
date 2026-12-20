# OAuth2 Proxy in Kubernetes

Step by step guide of how to get up and running with [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) and securing services in Kubernetes

First of all, before doing anything else, make sure your config is correct by running proxy locally without any kubernetes stuff, e.g. here is example for Azure App Registration:

```bash
docker run -it --rm --name=oauth2-proxy -p 4180:4180 quay.io/oauth2-proxy/oauth2-proxy \
    --provider=oidc \
    --email-domain=* \
    --upstream=file:///dev/null \
    --http-address=0.0.0.0:4180 \
    --provider-display-name=azure \
    --client-id=********-****-****-****-************ \
    --client-secret=**_*********-************************ \
    --redirect-url=http://localhost:4180/oauth2/callback \
    --oidc-issuer-url=https://login.microsoftonline.com/********-****-****-****-************/v2.0 \
    --cookie-secret=********************************
```

And here is example for GitHub App:

```bash
docker run -it --rm --name=oauth2-proxy -p 4180:4180 quay.io/oauth2-proxy/oauth2-proxy \
    --provider=github \
    --email-domain=* \
    --upstream=file:///dev/null \
    --http-address=0.0.0.0:4180 \
    --client-id=******************** \
    --client-secret=**************************************** \
    --redirect-url=http://localhost:4180/oauth2/callback \
    --cookie-secret=********************************
```

Note: for cookie secret use:

```bash
docker run -ti --rm python:3-alpine python -c 'import secrets,base64; print(base64.b64encode(base64.b64encode(secrets.token_bytes(16))));'
```

Open [the local sign-in page](http://localhost:4180/oauth2/start) in your browser.

And only after successfull registration and redirection to a home page (which will show you 404 page not found) proceed further. Believe or not it will save you hours.

## Nginx Ingress or how it all works

There are two key annotations for an external authentication in nginx ingress:

- `nginx.ingress.kubernetes.io/auth-url` - is an url which will be called to see if current request is authenticated or not
- `nginx.ingress.kubernetes.io/auth-signin` - is an url to which anonymous user will be redirected to authenticate

Before moving further we need to see how it actually works (otherwise it will be black magic)

Suppose we have following app which we want to hide behind authorization (nothing fancy, simple deployment, service and ingress):

`app1.yml`

```yaml
---
apiVersion: v1
kind: Namespace
metadata:
  name: demo
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app1
  namespace: demo
  labels:
    app: app1
spec:
  replicas: 1
  selector:
    matchLabels:
      app: app1
  template:
    metadata:
      labels:
        app: app1
    spec:
      containers:
        - name: app1
          image: mendhak/http-https-echo
          ports:
            - name: app1
              containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: app1
  namespace: demo
spec:
  type: ClusterIP
  selector:
    app: app1
  ports:
    - name: app1
      protocol: TCP
      port: 80
      targetPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app1
  namespace: demo
spec:
  rules:
    - host: app1.cub.marchenko.net.ua
      http:
        paths:
          - pathType: ImplementationSpecific
            path: /
            backend:
              service:
                name: app1
                port:
                  number: 80
```

For very first experiment we going to use [httpbin.org](https://httpbin.org/) which has endpoints we need

Add following annotations to ingress:

```yml
nginx.ingress.kubernetes.io/auth-url: https://httpbin.org/status/200
nginx.ingress.kubernetes.io/auth-signin: https://httpbin.org/html
```

Whenever request is comming to our app, underneath nginx will call `https://httpbin.org/status/200` which will return `200 OK`, so ingress will think that user is authenticated and proceed

We can test it:

```bash
curl -i -s http://app1.cub.marchenko.net.ua | head -n 1
# HTTP/1.1 200 OK
```

Now lets flip that and pretend we are not authenticated:

```yml
nginx.ingress.kubernetes.io/auth-url: https://httpbin.org/status/401
nginx.ingress.kubernetes.io/auth-signin: https://httpbin.org/html
```

```bash
curl -i -s http://app1.cub.marchenko.net.ua | grep -E "Location|HTTP"
HTTP/1.1 302 Moved Temporarily
Location: https://httpbin.org/html?rd=http://app1.cub.marchenko.net.ua%2F
```

As you can see, ingress is trying to redirect us to our fake signin page, also note that `rd` query string parameter added

Lets make some bashify on top on nginx config:

[Full example `auth.yml`](auth.yml)

Config is self explanatory and commented so lets give it a try:

```bash
# Check home page
curl auth.cub.marchenko.net.ua
# Auth Home Page

# Check anonymous user, should return 401
curl -s -i auth.cub.marchenko.net.ua/check | head -n 1
# HTTP/1.1 401 Unauthorized

# Check logged int, should return 200
curl -s -i -H "Cookie: authorization=123" auth.cub.marchenko.net.ua/check | head -n 1
# HTTP/1.1 200 OK

# Check login, should return 302
curl -s -i auth.cub.marchenko.net.ua/login?rd=https://marchenko1985.github.io/ | grep -E "Location|HTTP"
# HTTP/1.1 302 Moved Temporarily
# Location: https://github.com/login/oauth/authorize?client_id=********************&redirect_uri=https://auth.cub.marchenko.net.ua/callback&state=https://marchenko1985.github.io/

# Check callback, should return 302
curl -s -i 'http://auth.cub.marchenko.net.ua/callback?code=1234567890&state=https://marchenko1985.github.io/' | grep -E "Location|HTTP"
# HTTP/1.1 302 Moved Temporarily
# Location: https://marchenko1985.github.io/

# Check logout, should return 302
curl -s -i  -H "Cookie: authorization=123" auth.cub.marchenko.net.ua/logout | grep -E "Location|HTTP"
# HTTP/1.1 302 Moved Temporarily
# Location: http://app1.cub.marchenko.net.ua
```

So we almost implemented our own auth proxy, the last thing is to change annotations:

```yml
nginx.ingress.kubernetes.io/auth-url: http://auth.cub.marchenko.net.ua/check
nginx.ingress.kubernetes.io/auth-signin: http://auth.cub.marchenko.net.ua/login
```

Navigate to yours [app1.cub.marchenko.net.ua](http://app1.cub.marchenko.net.ua) and you should be redirected to login pages, after successfull login back to callback and back to app. Also you should see your cookie being set.

Technically it is how everything work underneath and is enought to move further, except one bonus point which is good to check right now

There are few other [external annotations](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/#external-authentication) available which we might be interested in:

- `nginx.ingress.kubernetes.io/auth-signin-redirect-param: redirect_uri` - rename `rd` query string parameter to `redirect_uri`, which will hold url from where we have come to login page
- `nginx.ingress.kubernetes.io/auth-cache-key: $cookie_authorization` - will cache check results based on given cookie
- `nginx.ingress.kubernetes.io/auth-cache-duration: 200 202 401 5m` - how long cache should be valid, `200 202 401 5m` is default value and will cache responses with given status codes for 5 minutes

Try to see `kubectl logs -l app=auth -f` and after logging in refresh app few times, you should not see new requests

## How oauth2-proxy is deployed

We gonna need to apply:

- `oauth2-proxy` deployment
- `oauth2-proxy` service

For each of our apps we will apply:

- `app1` deployment
- `app1` service
- `app1-oauth2-proxy` ingress for `/oauth2/*`
- `app1` ingress for `/*`

Note that there is no ingress for proxy, but two ingresses per app, one is usual ingress we all applied many times, and second one is to catch all requests to `/oauth2` and route them to our proxy service

## oaut-proxy.yml

`oauth2-proxy.yml`

```yaml
---
apiVersion: v1
kind: Namespace
metadata:
  name: demo
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: oauth2-proxy
  namespace: demo
  labels:
    app: oauth2-proxy
spec:
  replicas: 1
  selector:
    matchLabels:
      app: oauth2-proxy
  template:
    metadata:
      labels:
        app: oauth2-proxy
    spec:
      containers:
        - name: oauth2-proxy
          image: quay.io/oauth2-proxy/oauth2-proxy:latest
          imagePullPolicy: Always
          args:
            - --provider=oidc
            - --email-domain=*
            - --upstream=file:///dev/null
            - --http-address=0.0.0.0:4180
            - --provider-display-name=azure
            # do not forget to change this
            - --client-id=********-****-****-****-************
            - --client-secret=**_*********-************************
            - --redirect-url=http://app1.cub.marchenko.net.ua/oauth2/callback
            - --oidc-issuer-url=https://login.microsoftonline.com/********-****-****-****-************/v2.0
            - --cookie-secret=********************************
          ports:
            - containerPort: 4180
              protocol: TCP
---
apiVersion: v1
kind: Service
metadata:
  name: oauth2-proxy
  namespace: demo
  labels:
    app: oauth2-proxy
spec:
  ports:
    - name: http
      port: 4180
      protocol: TCP
      targetPort: 4180
  selector:
    app: oauth2-proxy
```

## app2.yml

[Full example `app2.yml`](app2.yml)

Note that for everything to work you gonna need https so need to deal with cert manager or cover with cloudflare

## Custom Proxy

There is one issue with GitHub integration, because it has only one callback URL we are forced to register new apps for all our services which makes no sense at all (Azure from the other had has as many callbacks as you wish)

https://www.callumpember.com/Kubernetes-A-Single-OAuth2-Proxy-For-Multiple-Ingresses/ - really good article describing possible workaround with nginx sidecar

But we are going to go even further and just implement our own proxy (why not, after playing with nginx configs it seems to be not so hard)

So it needs to be a service implementing the same logic as in nginx config, also we gonna need to encrypt cookie

Because I do not want to deal with docker images we gonna put whole service into config map it will be fun

So here is a starting point:

[Full example `oauth3-proxy.js`](oauth3-proxy.js.txt)

And here is our deployment:

[Full example `oauth3-proxy.yml`](oauth3-proxy.yml)

And sample app:

`app3.yml`

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app3
  namespace: demo
  labels:
    app: app3
spec:
  replicas: 1
  selector:
    matchLabels:
      app: app3
  template:
    metadata:
      labels:
        app: app3
    spec:
      containers:
        - name: app3
          image: nginx:alpine
          ports:
            - name: app3
              containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: app3
  namespace: demo
spec:
  type: ClusterIP
  selector:
    app: app3
  ports:
    - name: app3
      protocol: TCP
      port: 80
      targetPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app3
  namespace: demo
  annotations:
    nginx.ingress.kubernetes.io/auth-url: 'http://auth.cub.marchenko.net.ua/check'
    nginx.ingress.kubernetes.io/auth-signin: 'http://auth.cub.marchenko.net.ua/login'
spec:
  rules:
    - host: app3.cub.marchenko.net.ua
      http:
        paths:
          - backend:
              service:
                name: app3
                port:
                  number: 80
            path: /
            pathType: ImplementationSpecific
```

If everything is ok inside proxy logs you will see something like:

```
Listening: 0.0.0.0:80
Unauthorized - can not find "oauth3-proxy" cookie in given cookies "undefined"
Unauthorized - can not find "oauth3-proxy" cookie in given cookies "undefined"
curl -s -i -X POST -H 'Accept: application/json' -H 'Content-Type: application/json' https://github.com/login/oauth/access_token -d '{"client_id":"***********","client_secret":"***********","code":"***********"}'
200 OK
{"access_token":"gho_***********","token_type":"bearer","scope":"read:user,user:email"}
```

And see something like this screenshot on a home page:

![screenshot](oauth3-proxy.png)

## Azure Active Directory Proxy

Here is one more example of **aad-proxy**

[Full example `aad-proxy.go`](aad-proxy.go)

And its demo deployment

[Full example `aad-proxy.yml`](aad-proxy.yml)
