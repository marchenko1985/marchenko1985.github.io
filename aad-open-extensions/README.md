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
