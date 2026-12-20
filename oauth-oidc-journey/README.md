# Trace OAuth 2.0 and OpenID Connect from sign-in to a protected comments API

I built a small authorization service in Node.js and then tried the same endpoints in .NET. The useful test was a comments API. Signing in was only the first step. The API still had to decide whether the caller could read, create or delete a comment.

## Follow one browser request

The person is the resource owner. The application is the client. The authorization server handles sign-in and issues tokens. The comments API is the resource server. A browser application cannot keep a client secret. A server-side client can authenticate at the token endpoint, but its client ID alone is public.

```mermaid
sequenceDiagram
    participant Browser
    participant Client
    participant Issuer
    participant Comments
    Client->>Browser: Redirect to authorization endpoint
    Browser->>Issuer: Client ID, redirect URI, scopes, state, nonce, PKCE challenge
    Issuer->>Browser: Redirect to registered callback with code and state
    Browser->>Client: Callback
    Client->>Issuer: Redeem code with verifier and redirect URI
    Issuer->>Client: Access token and OIDC ID token
    Client->>Comments: Access token intended for comments
    Comments->>Client: Result or authorization error
```

1. Register exact redirect URIs and permitted grants. Start with the configured issuer. Read its discovery document at `/.well-known/openid-configuration` and check that the returned issuer matches. The lab used `/authorization`, `/token` and `/jwks`. Other providers use different paths.
2. Create a fresh verifier for each login. Send `BASE64URL(SHA256(ASCII(verifier)))` as the S256 code challenge. Bind `state` and the OIDC `nonce` to the browser session and retain the verifier for redemption.
3. Request `response_type=code` and include `openid` when the client needs authentication. After the callback validate state, handle denial, then redeem the short-lived single-use code at the token endpoint with the original redirect URI and verifier. A confidential client also authenticates there.
4. Validate the ID token with the provider’s library, including issuer, audience, signature, expiry and nonce. Identify the account by issuer and subject. Email can change. Pass the access token to the API in the Authorization header over TLS.

## Which token goes where?

The ID token tells the client about authentication. Its audience is the client. The access token grants access to a resource and may be opaque. A refresh token goes only to the authorization server. An API accepting an ID token just because the same provider signed it confuses those roles.

In the JWT experiment the issuer kept its signing key private and published public verification keys through JWKS. Configure the resource server with the trusted issuer and intended API audience. Let maintained middleware validate the signature and lifetime, constrain allowed algorithms and handle key rotation. Reading decoded JSON alone proves nothing. For opaque tokens follow the provider’s validation or introspection contract.

## Check authorization at the endpoint

These were the policy boundaries in the ASP.NET Core experiment. The policy names have to be registered and check the actual scope claims. A single space-separated `scope` claim must be split into complete values.

```csharp
app.MapGet("/comments", () => "read").RequireAuthorization("comments.read");
app.MapPost("/comments", () => "create").RequireAuthorization("comments.write");
app.MapDelete("/comments", () => "delete").RequireAuthorization("comments.admin");
```

A missing, expired or wrong-audience bearer token should produce 401. A valid token with only `comments.read` should be able to read and receive 403 on deletion. Also check ownership of the particular resource. A scope alone does not establish ownership.

## Other flows I compared

- **Refresh.** Request offline access only if needed. A refresh token is optional. Protect it, handle rotation and require sign-in again after revocation. A backend can keep tokens out of browser storage using an authenticated session with CSRF protection.
- **Service identity.** Client credentials represent the application itself. There is no signed-in user. Use a workload identity or a confidential client with narrowly granted application permissions.
- **On behalf of a user.** The middle tier first validates the inbound token intended for it. It then authenticates to the provider and requests a new token for the downstream API. Microsoft’s on-behalf-of flow uses a JWT bearer assertion and `requested_token_use=on_behalf_of`. An arbitrary token forwarded to another audience is inappropriate.
- **Input-constrained devices.** [Device authorization](https://www.rfc-editor.org/rfc/rfc8628) moves user interaction to another browser. The device follows the polling interval and handles authorization pending, denial and expiry.
- **Historical grants.** The lab included implicit and password grants to understand RFC 6749. For new interactive clients use authorization code with PKCE. Avoid putting tokens in redirects or collecting the identity provider’s password.

The [.NET playground](authnet/playground/Program.cs) and [scratch implementation](authnet/scratch/Program.cs) show the endpoint shapes and signing setup. The issuer intentionally omitted validation and client checks. Keep it isolated. The [project settings](dependencies.txt) document the original dependencies. For implementation decisions read [OAuth security best practices](https://www.rfc-editor.org/rfc/rfc9700), [OpenID Connect Core](https://openid.net/specs/openid-connect-core-1_0.html) and the [Microsoft delegated flow](https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-on-behalf-of-flow).
