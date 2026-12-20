# React to Microsoft Entra user changes with a Graph subscription

We reconciled GitHub membership against our directory when someone left. Checking a public email on a schedule delayed discovery and could misidentify people. I wanted an event to trigger a fresh user lookup. The lab saw notifications after roughly a minute.

Create a subscription with an authorized `POST https://graph.microsoft.com/v1.0/subscriptions` request. Fill in the callback, a permitted future expiration and a random per-subscription secret before sending this template.

```json
{
  "changeType": "created,updated,deleted",
  "resource": "/users",
  "notificationUrl": "https://example.org/graph/events",
  "expirationDateTime": "<UTC_EXPIRATION>",
  "clientState": "<RANDOM_SECRET>"
}
```

The initial POST to the callback has a `validationToken` query parameter. Return its URL-decoded value as plain text with status 200 within ten seconds. Quoting it as JSON breaks validation. Later deliveries can contain several notifications in `value`. Check the subscription ID, tenant and `clientState` for each, enqueue the event and acknowledge promptly.

An update alone does not mean the account was disabled. Look up the user by directory ID and request `accountEnabled` explicitly. Dedupe notifications, handle deletion separately and review the account mapping before removing access. Schedule renewal before the returned expiration and keep periodic reconciliation for missed events.

[Read directory users](../../01/microsoft-graph-aad-users/README.md) · [Graph webhook delivery](https://learn.microsoft.com/en-us/graph/change-notifications-delivery-webhooks)
