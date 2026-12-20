# Publishing login events with YUI 2 EventProvider

In YUI 2, `YAHOO.util.EventProvider` lets unrelated widgets communicate without a shared DOM element. Load the YUI event module first and share one provider instance between the subscriber and the login callback.

```js
var events = new YAHOO.util.EventProvider()
events.createEvent('CustomEventUserLoggedIn')

events.subscribe('CustomEventUserLoggedIn', function (user) {
  alert(user.login + ': ' + user.name)
})

// After the server confirms login:
events.fireEvent('CustomEventUserLoggedIn', {
  login: 'user@example.com',
  name: 'Example'
})
```

The provider uses the flat callback signature by default. The first argument is the published object. The [jQuery equivalent](../jquery-custom-events/README.md) supplies an event object before the payload.
