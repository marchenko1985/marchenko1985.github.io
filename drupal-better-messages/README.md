# Remove the default borders and icons from Drupal Better Messages

The [Better Messages](https://www.drupal.org/project/better_messages) popup used Drupal’s status, warning and error styles inside its own frame. This override removes the inner decoration. Keep the severity in the message text because all three states lose their background icons.

![Original popup](122.png)

**Styles:**

```css
#better-messages-default div.status,
#better-messages-default div.error,
#better-messages-default div.warning {
  padding: 0 10px;
  background: none;
  border: none;
}
```

![Popup after the CSS override](211.png)
