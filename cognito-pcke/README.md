# Sign in through Google and Amazon Cognito with browser PKCE

Two redirect URIs were easy to confuse. Google redirects to the Cognito domain’s `/oauth2/idpresponse`. Cognito redirects to the application, which in my lab was `http://localhost:3000`. The browser client has no client secret. The Google provider credential belongs in Cognito.

The Terraform experiment used the AWS provider 5.94.1, a user pool, a Google identity provider, an app client and a hosted domain. For this flow enable authorization code and the required scopes only. The original also enabled implicit unnecessarily. An identity pool is separate and needed only if the app must obtain AWS credentials.

## Create the verifier before redirecting

A UUID is 36 characters, shorter than PKCE’s 43-character minimum. Base64url encoding 32 random bytes without padding gives 43.

```javascript
function base64url(bytes) {
  return btoa(String.fromCharCode(...bytes)).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '')
}
const verifier = base64url(crypto.getRandomValues(new Uint8Array(32)))
const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier))
const challenge = base64url(new Uint8Array(digest))
const state = crypto.randomUUID()
sessionStorage.setItem('login', JSON.stringify({verifier, state}))
```

Send `response_type=code`, the client ID, redirect URI, scopes, state, challenge and `code_challenge_method=S256` to Cognito’s `/oauth2/authorize`. Use a fresh nonce for OIDC and validate it in the ID token.

On the callback check state against the saved login and handle provider errors. Redeem the code at `/oauth2/token` with the original verifier, identical redirect URI, client ID and `grant_type=authorization_code` as form data. Clear the temporary state and remove the code from the browser URL. Use a maintained OIDC client for validation and renewal.
