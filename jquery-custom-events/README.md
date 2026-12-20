# Passing login data to a jQuery event handler

Bind the listener to the same element that publishes the event. jQuery passes the event first and the extra data second. The 2010 example used `.bind()`. With jQuery 1.7 or later, use `.on()`.

```js
const events = $('body')
events.on('CustomEventUserLoggedIn', function (event, user) {
  console.log(user.login, user.name)
})

// In the success callback after the server confirms login:
events.trigger('CustomEventUserLoggedIn', [
  { login: 'user@example.com', name: 'Example' }
])
```

Run this after the body exists. A script can trigger the event itself, so use it for UI updates only. Compare the [YUI EventProvider version](../yui-custom-events/README.md), which uses a separate event source.
