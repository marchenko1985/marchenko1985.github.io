# List disabled Microsoft Entra users with Microsoft Graph

I needed to reconcile accounts in a third-party application with the directory. A disabled account is different from a user missing from a partial response. Match by the stable directory object ID, request `accountEnabled` explicitly and follow every page before proposing changes.

The background job used an app registration and client credentials. For listing full user profiles, grant the Microsoft Graph **application** permission `User.Read.All` with administrator consent. A delegated `User.Read` grant only covers the signed-in user. Prefer a managed identity or certificate to a stored client secret.

```javascript
async function disabledUsers(accessToken) {
  let url = 'https://graph.microsoft.com/v1.0/users?$select=id,displayName,accountEnabled'
  const disabled = []
  while (url) {
    const response = await fetch(url, {
      headers: { Authorization: 'Bearer ' + accessToken }
    })
    if (!response.ok) throw Error('Graph HTTP ' + response.status)
    const page = await response.json()
    disabled.push(...page.value.filter(user => user.accountEnabled === false))
    url = page['@odata.nextLink']
  }
  return disabled
}
```

Use a Graph access token acquired for `https://graph.microsoft.com/.default`. If a page fails, retry according to `Retry-After` or fail the entire report. Review guests, missing IDs and exclusions before deprovisioning. The sample only lists candidates.

The portal and `az ad app` both configure the registration. Granting consent is separate from declaring a permission. I also tried [device code flow](https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-device-code) for interactive use. It needs a public client and a person to sign in. [List users reference](https://learn.microsoft.com/en-us/graph/api/user-list) · [Original dependencies](dependencies.txt)
