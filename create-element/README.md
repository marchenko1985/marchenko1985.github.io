# Chain DOM element creation in a small JavaScript demo

I wanted to build a form and a list without a framework. Each helper in the [single-file demo](demo.html.txt) returns the element so the next method can keep working on it.

```js
document.createElement('input')
  .withAttributes({ type: 'checkbox', id: 'item-1' })
  .withAttribute('required', true)
  .withAttribute('onchange', event => console.log(event.target.checked))
```

Strings go through `setAttribute`. Functions and booleans become properties. For example, `required="false"` still enables the HTML attribute, while assigning the property `false` clears it. `withChild` also accepts an array of nodes. The prototype methods affect every HTMLElement on the page, so I kept this approach confined to a demo.
