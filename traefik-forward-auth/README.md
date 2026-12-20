# Trace a Traefik ForwardAuth request through an OAuth login

I wanted to protect several services without implementing login in each one. Traefik asks a separate service whether to forward an incoming request. A 2xx response lets the original request reach the backend. Other responses, including a redirect or 401, go to the client.

![Request flow from Traefik through the authentication service to the backend](authforward.png)

## Inspect the original request

In a local test a POST to `/?foo=bar` appeared at the auth service through `X-Forwarded-Method`, `X-Forwarded-Host` and `X-Forwarded-Uri`. The auth subrequest itself can have a different method. I used `?user=alice` to test the allow branch. A query parameter cannot establish identity.

## Use a session

I tried hand-written GitHub OAuth and Google OIDC callbacks. The login service needs an exact registered callback, session-bound state, a validated return path and a short-lived secure cookie. For OIDC also verify the ID token and nonce. Authorize the account separately. Keep the callback outside the protected route to avoid a redirect loop.

The oauth2-proxy variant exposed a dedicated check endpoint. With `--set-xauthrequest=true` it could return the following identity headers.

```yaml
http:
  middlewares:
    require-login:
      forwardAuth:
        address: http://auth:4180/oauth2/auth
        trustForwardHeader: false
        authResponseHeaders:
          - X-Auth-Request-User
          - X-Auth-Request-Email
```

Attach the middleware to the protected router. The check endpoint returns 401 for an absent session. A browser still needs a sign-in route or error middleware to start login. Only allow the proxy to reach the backend and strip spoofed identity headers. Keep cookie security enabled outside isolated HTTP development.

Test without cookies, after login, after expiry and with a user who is signed in but lacks access. [OAuth and OIDC experiment](../../../2023/08/oauth-oidc-journey/README.md)
