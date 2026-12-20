# Verify Microsoft Entra and GitHub Actions identities in a Go API

The Go experiment protected a small endpoint without distributing an API key. I tried two trusted issuers. Each required its own validation rules and a separate decision about who could use the endpoint.

| Caller | Expected audience | Authorization after verification |
| --- | --- | --- |
| Microsoft Entra | This API’s registered audience | Required application role or delegated scope and, where needed, approved tenant group |
| GitHub Actions | A dedicated audience for the service | Exact permitted repository subject and branch or environment |

I used issuer discovery and `go-oidc` to obtain verification keys. The original Microsoft example used `SkipClientIDCheck: true`. That skipped a critical audience check. A genuine token intended for Azure management or Microsoft Graph grants no access to this API. Use an access token intended for the API and a validator supporting the issuer’s access token format. Pin the tenant and token version. A missing groups claim can signal group overage. Resolve that case explicitly or deny access.

For GitHub, the provider is `https://token.actions.githubusercontent.com`. The workflow can choose an audience, so a matching audience alone cannot identify the repository. The original subject prefix allowed every repository owned by the organization. A narrower example is `repo:example/project:ref:refs/heads/main`. Environment-based subjects have a different form.

Parse the Bearer scheme explicitly. Verify signature, issuer, audience and time bounds before evaluating claims. Test a valid token sent to the wrong service, a different repository, an expired token and a valid identity without the required role. Configure the issuer list in advance. [Original Go dependencies](dependencies.txt)
