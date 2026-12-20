# Observe JavaScript array edits and nested properties with Proxy

The first render worked. Then I reassigned the array to `items.filter(...)` and later edits stopped triggering the handler. `filter` returns a new array outside the proxy. Keeping the original proxy and calling `splice` through it preserved observation.

```javascript
const handler = {
  set: function (obj, prop, value) {
    obj[prop] = value
    render()
    return true
  }
}

const proxied = new Proxy(items.map(item => new Proxy(item, handler)), handler)
```

An array trap sees assignments to indices and length. To observe `item.name` as well, wrap each item, including new ones pushed later. Mutations through the original references bypass the traps. A single splice can trigger multiple renders. Schedule one render per batch if that matters.

[Complete browser demo](demo.html.txt)

![List edited through proxied objects](screenshot.png)
