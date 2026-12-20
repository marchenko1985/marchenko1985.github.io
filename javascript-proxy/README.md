# JavaScript Proxy

or why you may not need any framework

complete description of proxy can be found on [mdn](https://developer.mozilla.org/docs/Web/JavaScript/Reference/Global_Objects/Proxy)

but in general the simplest example will be:

```js
const data = {
  foo: 'bar',
  acme: 42
}

const proxied = new Proxy(data, {
  get: function (obj, prop) {
    console.log({proxy: 'get', obj, prop})
    return obj[prop]
  },
  set: function (obj, prop, value) {
    console.log({proxy: 'set', obj, prop, value})
    obj[prop] = value
    return true
  }
})
```

the most painful and important thing here is that you should not mutate your objects

aka if you are proxying an array and removing items from it like `items = items.filter(...)` you are loosing propxy, thats why it will work only once

the same is true for inner objects

for demo i will be using previous note about [createElement](/create-element) to reduce amount of UI creation code

we will be doing shoping cart demo which will list render of items and allow to modify them, aka:

```js
const items = [
  {id: 1, name: 'product 1', quantity: 1, price: 9.99},
  {id: 2, name: 'product 2', quantity: 2, price: 19.99},
]

function render() {
  // ...
}
```

![screenshot](screenshot.png)

the problem here is that whenever we made changes we gonna need to call render function manualy

so why not wrap everything into proxy and whenever something changed call it, aka:

```js
const proxied = new Proxy(items, {
  set: function (obj, prop, value) {
    obj[prop] = value
    render()
    return true
  }
})
```

but we also need to do the same with actual items, otherwise we wont detect changes to quantity so we ended up with:

```js
const handler = {
  set: function (obj, prop, value) {
    obj[prop] = value
    render()
    return true
  }
}

const proxied = new Proxy(items.map(item => new Proxy(item, handler)), handler)
```

the only last piece is to not forget that whenever we adding something to list we should also wrap it in proxy (technically we may override push method but somehow it behaves really weird)

so at the very end we have something like:

[Full example `demo.html`](demo.html.txt)
