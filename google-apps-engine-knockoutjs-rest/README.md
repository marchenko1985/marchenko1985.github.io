# Bind a Knockout.js server list and edit form to Google App Engine

I split the page into two binding roots. `ServerCollection` owns the rows in `#servers`. `ServerForm` holds a draft for `#serverForm`. Binding each root once keeps the form and list from competing for the same DOM elements.

```js
ko.applyBindings(ServerCollection, $('#servers').get(0))
ko.applyBindings(ServerForm, $('#serverForm').get(0))
```

The [HTML and JavaScript](index.html.txt) use a zero ID for a new server. The [Python 2 handler](main.py.txt) accepts JSON at `/servers`. GET lists the records, POST creates one, and PUT and DELETE look up the ID in the request body even though the route also accepts a path suffix.

This was a shared Datastore demo. Before reusing the design, validate names and hosts, authorize each change, and handle missing IDs. The [earlier App Engine task list](../../09/simple-todo-app-for-google-apps-engine/README.md) illustrates how a shared query changes visibility.
