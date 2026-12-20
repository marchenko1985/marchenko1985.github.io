# Create a Drupal node from WordPress through Services XML-RPC

My test ran from the WordPress root using its IXR client against a Drupal Services endpoint. Login alone was insufficient. Later requests required the session cookie and the CSRF token from the same session.

1. Call `user.login` over HTTPS with a dedicated account. Keep the returned `session_name` and `sessid` in memory.
2. Send that cookie with `user.token`. Add the returned token as `X-CSRF-Token` on the same client.
3. Call `node.create` with the content type and Drupal field arrays. Check for a fault before reading `nid`.
4. Pass the new ID to `node.retrieve` and verify the saved value. End the session with `user.logout`.

The important field shape in my example was `field_customer_name[und][0][value]`. Here `und` means language-neutral and zero selects the first value.

```php
$node = array(
    'type' => 'customer_call',
    'status' => 1,
    'field_customer_name' => array(
        'und' => array(array('value' => 'Hello'))
    )
);
if (!$client->query('node.create', $node)) {
    throw new RuntimeException('Drupal node creation failed');
}
$created = $client->getResponse();
```

This assumes an authenticated client and the original Drupal field definitions. `status = 1` requested publication. The old debugging dumps included session data, so I omitted them. Check the endpoint’s enabled resources and the user’s permissions separately.
