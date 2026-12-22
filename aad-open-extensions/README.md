# Attach application metadata to a Microsoft Entra user with a Graph open extension

For the [WireGuard experiment](../../01/kubernetes-wireguard/README.md) I wanted each user associated with a peer. Microsoft Graph open extensions let an application store a small piece of metadata on the user. I would store a reference to the peer and keep private keys out of the directory.

```http
POST https://graph.microsoft.com/v1.0/users/{user-id}/extensions
Content-Type: application/json

{
  "@odata.type": "microsoft.graph.openTypeExtension",
  "extensionName": "org.example.vpn",
  "peerReference": "peer-42"
}
```

Send an authorized Graph request and retain the returned extension ID. Use `GET /users/{user-id}/extensions/{extension-id}` to read it and `PATCH` on the same path to change it. Include the existing properties you want to keep. Use a stable namespace to avoid collisions with other applications.

Use the directory object ID for matching. Filtering users by `accountEnabled` and reading group members are separate queries. Follow `@odata.nextLink` for each. A [change notification](../msgraph-subscribe-users/README.md) can trigger a fresh lookup. Reconcile periodically because a webhook may be missed.

## When an automation needs to find users by a property

For the VPN lookup I already knew the user ID. Now turn the question around. Which users have opted into a nightly automation? An open extension is awkward here because Graph doesn't support filtering a collection by the values inside it. A [schema extension](https://learn.microsoft.com/en-us/graph/extensibility-overview) gives the properties a declared type and supports filtering on users.

I explored this in May 2023 while adapting the HashiCups Terraform provider tutorial. There were three different operations hiding behind the word “extension”.

| Question | Microsoft Graph request |
|---|---|
| What schemas can the caller see? | `GET /v1.0/schemaExtensions` |
| Which properties and target types does one schema declare? | `GET /v1.0/schemaExtensions/{schema-id}` |
| What value does this user have? | `GET /v1.0/users/{user-id}?$select=id,{schema-id}` |

The Go sandbox called `client.SchemaExtensions().Get(ctx, nil)` and printed descriptions from the first page. The Terraform provider registered a data source ending in `_schemas`, but its schema was empty and the Graph read was commented out. It registered no managed resources. A provider that lists definitions still needs a separate operation to assign values to users.

Here is a reconstructed example. Assume an existing schema targeting `User` with a string property called `schedule`. Substitute its actual Graph ID for `extabc12345_automation` in both requests. Use an authorized caller with permission to update the intended user.

```http
PATCH https://graph.microsoft.com/v1.0/users/{user-id}
Content-Type: application/json

{
  "extabc12345_automation": {
    "schedule": "nightly"
  }
}
```

```http
GET https://graph.microsoft.com/v1.0/users?$select=id,extabc12345_automation&$filter=extabc12345_automation/schedule%20eq%20'nightly'
```

Read back the user directly before testing the collection filter. A missing field in a default user response can mean it wasn't selected. Follow pagination on the collection. When updating a multi-property extension, read and preserve the other values you need.

One more trap from the sandbox was calling `/me` before listing schemas. That requires a signed-in user. An unattended Terraform run using application credentials has no “me”. Test the actual operation with the identity that will run the automation. I would keep the schema definition in infrastructure configuration and let the system that owns each user's schedule maintain the values.
