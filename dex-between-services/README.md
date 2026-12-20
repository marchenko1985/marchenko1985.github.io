# Why my Dex test could sign in a person but not a background service

I ran Dex with SQLite, a static client and the example application. Interactive authorization worked. I then registered `dotconsumer` and tried to obtain a token for the application itself without a user.

```bash
curl -fsS http://localhost:5556/dex/.well-known/openid-configuration |
  jq '{issuer, token_endpoint, grant_types_supported}'
```

The 2023 configuration did not advertise `client_credentials`. A static client ID and secret authenticated a client during code redemption, but that did not enable an independent grant. The token exchange experiment also expected `connector_id` and an existing upstream identity. It could not mint a service identity from a client registration alone.

Recheck the deployed Dex version, configuration and discovery document before applying this result elsewhere. For [Kubernetes workloads](../kubernetes-oidc-between-services/README.md) I also tried projected service account tokens. Decide what identity the receiving API should accept before choosing a provider. [Original .NET dependencies](dependencies.txt)
