# Compare GitHub Actions workload federation with a registry credential broker

I wanted several repositories to publish images to Azure Container Registry without maintaining a password for each one. The concern was a limit on federated identity entries. I did not record a verified quota, so check the current limits before introducing a broker.

## The trust decision

A workflow job with `id-token: write` can request a GitHub OIDC token. That permission alone grants no Azure access. Configure the receiving identity to trust the exact issuer, expected audience and approved subject. Limit which repositories, environments and refs can use it. A pull request identity is different from the main branch identity.

For Azure federation the usual audience is `api://AzureADTokenExchange`. After the exchange, the workload uses a short-lived Azure access token for the intended resource. Registry login is another step. Scope the resulting identity to the required repositories and operations.

## What I tried

The .NET prototype used Azure.Identity inside an intermediary. Its `DefaultAzureCredential` represented the intermediary, so the service needed its own authorization policy for the GitHub caller and a fixed list of allowed downstream operations.

For a smaller experiment I put oauth2-proxy in front of a static file with registry credentials and requested a custom `acr` audience. It demonstrated JWT-based access control, but every successful caller received reusable credentials. Restricting only the repository owner still admits unrelated workflows. Never log an OIDC token, even hex-encoded, or serve registry credentials from a ConfigMap.

I would use [direct GitHub to Azure federation](https://learn.microsoft.com/en-us/azure/developer/github/connect-from-azure-openid-connect) where possible. If an intermediary is necessary, have it perform a narrowly authorized operation or issue short-lived scoped credentials.
