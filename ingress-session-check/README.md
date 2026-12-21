# Putting an Entra sign-in check in front of Kubernetes apps

Could I give several internal tools a common sign-in screen without adding Microsoft identity code to each app? I tried building the small service behind the external authentication hook in ingress-nginx. The experiment was called Permisso.

The distinction I want to remember is where the decision happened. The ingress asked a separate HTTP endpoint whether it could forward each request. The app didn't handle the OAuth callback and the authentication service didn't have to proxy the app's traffic.

## Two requests for one page

Here is the shape of the original ingress configuration with example hosts. These annotations belong to the historical ingress-nginx controller.

```yaml
metadata:
  annotations:
    nginx.ingress.kubernetes.io/auth-url: "https://auth.example.org/check"
    nginx.ingress.kubernetes.io/auth-signin: "https://auth.example.org/login"
    nginx.ingress.kubernetes.io/auth-response-headers: "set-cookie"
```

1. A browser requests a report. The ingress makes a subrequest to `/check` carrying the cookie and user agent. A missing session returns 401. The ingress sends the browser to `/login` with the original destination in `rd`. Check how the controller builds that parameter. The handler rejected a missing destination.
2. The login handler redirects to Microsoft. After sign-in the browser returns to `/callback` with an authorization code. The service exchanges it, reads the ID token, writes an encrypted cookie and redirects back to the report.
3. This time `/check` returns 204. The ingress forwards the original request to the report service. The browser receives the report, never the empty 204 response.

Keep the login and callback routes outside the rule protecting the app or the login redirect can lead straight back to itself.

## The interesting path was the second visit

The ASP.NET handler stored expiry, user agent and refresh information in the encrypted session. This is the decision tree condensed from the demo.

```text
missing user agent or missing cookie      -> 401
cannot decrypt or read session            -> reject
user agent changed                        -> 401
session still valid                       -> 204
expired and no refresh token              -> 401
refresh failed or no usable ID token      -> 401
refresh succeeded                         -> write replacement cookie, 204
```

A successful refresh could still leave the browser holding an expired cookie. The service writes Set-Cookie on the **subrequest**. The response header annotation above concerns headers passed upstream. Verify separately that the controller sends the cookie on the **browser response**.

I'd test this with a short session lifetime. Load the report, wait for expiry, then load it twice. On the first load check the response for a replacement cookie and on the second check that the service doesn't refresh again. Also check cookie scope. A cookie confined to the login host won't accompany the request to the report host. A parent-domain cookie exposes it to every matching subdomain.

## How far did this get towards IAM?

The handler answered “does this browser have a session?” I couldn't find a per-application grant check in that path. To answer “can this person open this report?” I'd add a policy decision after validation, including after refresh. For example, map a trusted ingress route to a resource and check the tenant and user object IDs against grants for that resource. Return 403 for a signed-in user without a grant. Redirecting them to login again won't change their permissions.

Keep the upstream reachable only through the trusted gateway and discard client-supplied identity headers. Otherwise a direct request could skip the decision entirely.

For a new implementation I'd use maintained OIDC middleware and a supported gateway. The prototype carried the return URL in state and checked for a domain substring. Use a one-time state bound to the initiating browser, an exact allowlist for destinations, a fixed callback and full token validation. A user-agent match is easy to reproduce. I'd keep refresh tokens server-side and give the browser an opaque, secure, HttpOnly session cookie.

The useful comparison is [the oauth2-proxy setup](../../../2021/11/kubernetes-oauth2-proxy/README.md). If the only requirement is shared login, an existing proxy already handles much of the work. The part worth designing ourselves is the application-specific access decision.
