# Trace an ingress-nginx authentication request through oauth2-proxy

I first tested [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) locally with Azure and GitHub separately. I registered the exact callback URL, used a private client secret and a stable cookie secret, then started at `/oauth2/start` on port 4180. The local demo had no upstream at the root, so a 404 after the callback was possible. Check the session cookie and the response from `/oauth2/auth` before moving into Kubernetes.

## Two routes for one hostname

My [app2 manifest](app2.yml) used two Ingress resources. The application’s `/` route asks an internal service whether the current session is authorized. The separate `/oauth2` prefix routes to the proxy on port 4180 without that same check. Protecting the sign-in endpoint with itself creates a redirect loop.

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/auth-url: "http://oauth2-proxy.demo.svc.cluster.local:4180/oauth2/auth"
    nginx.ingress.kubernetes.io/auth-signin: "https://app.example.org/oauth2/start?rd=$escaped_request_uri"
```

The original mock returned 200 to let traffic through, then 401 to trigger sign-in. With the real proxy a successful check commonly returns 202. A 401 redirects the browser to the public login endpoint. `rd` holds the requested path. The custom provider expected `redirect_uri` instead, so I used `auth-signin-redirect-param` in that experiment.

Use HTTPS on the public routes and register `https://app.example.org/oauth2/callback` at the identity provider. Restrict access by the intended users, groups or organization. Verify an unauthorized user cannot reach the service directly. Keep credentials, cookies and authorization headers out of echo services and logs.

## Historical prototypes

The [mock authorization service](auth.yml), [Node handler](oauth3-proxy.js.txt) and [deployment](oauth3-proxy.yml) let me trace the redirects. I also wrote an [Azure AD handler](aad-proxy.go) with a [deployment example](aad-proxy.yml). These are experiments with old hosts and HTTP URLs. For deployment use a maintained provider implementation.

![Application after the custom sign-in flow](oauth3-proxy.png)
