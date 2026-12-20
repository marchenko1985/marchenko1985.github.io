# Read Search Console from GitHub Actions with Workload Identity Federation

GitHub issues a short-lived OIDC token. Google verifies its claims and lets the authorized principal impersonate a service account. Both tokens are sensitive, but the workflow needs no stored service account key.

1. Enable the Search Console, Security Token Service and IAM Service Account Credentials APIs. Give the service account read access to the property in Search Console.
2. Create a workload identity pool and an OIDC provider for `https://token.actions.githubusercontent.com`. Map `google.subject=assertion.sub` and `attribute.repository_id=assertion.repository_id`.
3. My original condition trusted all repositories under one owner. Narrow it to the intended repository and branch, for example `assertion.repository_id == '12345678' && assertion.ref == 'refs/heads/main'`. Substitute your repository ID and actual branch. Restrict the workflow claim too if other workflows should be excluded.
4. On the service account grant `roles/iam.workloadIdentityUser` to `principalSet://iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/POOL/attribute.repository_id/12345678`. This binding names the pool. The action needs the full provider path.

Set repository variables `WIF_PROVIDER` and `SERVICE_ACCOUNT` to the provider resource name and service account email.

```yaml
name: google
on:
  workflow_dispatch:
permissions:
  id-token: write
jobs:
  google:
    runs-on: ubuntu-latest
    steps:
      - uses: google-github-actions/auth@v3
        id: auth
        with:
          workload_identity_provider: ${{ vars.WIF_PROVIDER }}
          service_account: ${{ vars.SERVICE_ACCOUNT }}
          create_credentials_file: false
          token_format: access_token
          access_token_scopes: https://www.googleapis.com/auth/webmasters.readonly

      - run: |
          curl -fsS -H "Authorization: Bearer ${{ steps.auth.outputs.access_token }}" "https://searchconsole.googleapis.com/webmasters/v3/sites"
```

If authentication fails, compare the claim mapping, condition and principal binding. If the list lacks the expected URL, check property permissions for the impersonated email. [Google deployment pipeline guide](https://cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines).
