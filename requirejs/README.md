# Load RequireJS modules on first input or click

I wanted an unused form to cost as little as possible. `data-main` loads the entry script. After `domReady!`, typing requests `modules/suggest` and its AJAX dependency. Clicking requests `modules/greeting`. RequireJS caches the module, but each input event still runs its callback.

The files below show the load boundaries. Inspect the network log before and after typing. If the first request is slow, several callbacks can be waiting for the same module.

**index.html**

```html
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <title>Require.JS Sample Project</title>
  </head>
  <body>
    <input type="search" />

    <button>Say HI</button>

    <script src="js/require.js" data-main="js/index"></script>
  </body>
</html>
```

**js/index.js**

```js
require(['domReady!'], function (document) {
  var input = document.querySelector('input')

  input.addEventListener('input', function (event) {
    var self = this
    require(['modules/suggest'], function (suggest) {
      suggest.byTerm(self.value)
    })
  })

  document.querySelector('button').addEventListener('click', function (event) {
    event.preventDefault()

    require(['modules/greeting'], function (greeting) {
      greeting.sayHi(input.value)
    })
  })
})
```

**js/modules/suggest.js**

```js
define(['modules/ajax'], function (ajax) {
  return {
    byTerm: function (term) {
      ajax.getJSON('/suggest?term=' + encodeURIComponent(term), function (response) {
        console.log(response)
      })
    }
  }
})
```

The AJAX module is a stub. It logs the URL without making a request.

**js/modules/ajax.js**

```js
define(function () {
  return {
    getJSON: function (url, callback) {
      console.log('Retrieving JSON from ' + url)
      callback({ success: true, message: 'ok' })
    }
  }
})
```

**js/modules/greeting.js**

```js
define(function () {
  return {
    sayHi: function (name) {
      alert('Hello ' + name)
    }
  }
})
```

The button handler only asks for the greeting module on click.

## Bundling and minifying

```bash
r.js.cmd -o build.js
```

**build.js**

```js
;({
  preserveLicenseComments: false,
  baseUrl: '.',
  paths: {
    requireLib: 'require'
  },
  name: 'index',
  out: 'index.min.js',
  include: ['requireLib']
})
```
