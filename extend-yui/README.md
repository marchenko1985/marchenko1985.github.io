# Extend YAHOO.util.Element with attributes and events in YUI 2

I wanted a widget that kept its configuration and change notifications together. In YUI 2.8.0r4, load `yahoo-dom-event.js` and `element-min.js`, then give the class its own namespace. The constructor accepts a DOM element or its ID and a configuration object. Pass both to the superclass.

```js
YAHOO.namespace('example')
```



```js
YAHOO.example.MyClass = function (el, oConfigs) {
  YAHOO.example.MyClass.superclass.constructor.call(this, el, oConfigs)
}
YAHOO.extend(YAHOO.example.MyClass, YAHOO.util.Element)
```

## Define attributes before creating an instance

Call the inherited `initAttributes` first so the wrapper keeps its built-in element attributes. Define each additional attribute with `setAttributeConfig`.

```js
YAHOO.example.MyClass.prototype.initAttributes = function (oConfigs) {
  YAHOO.example.MyClass.superclass.initAttributes.call(this, oConfigs)
  this.setAttributeConfig('prop1', {
    value: 0,
    validator: YAHOO.lang.isNumber,
    owner: this,
    method: function (value) {
      this.get('element').title = String(value)
    }
  })
  this.setAttributeConfig('readOnlyProp', { readOnly: true, value: 5 })
  this.setAttributeConfig('writeOnceProp', { writeOnce: true })
  this.createEvent('myCustomEvent')
}
```

`value` supplies the default. `validator` accepts or rejects a proposed value. `method` runs after validation and before the new value is stored, so use its argument for the new value. I supplied `owner` to bind that callback to the widget.

I used `readOnly` for internal references that callers shouldn’t replace and `writeOnce` for options supplied at construction. For mutable defaults such as the original `Keywords` array, allocate a fresh array in `initAttributes` so two widgets don’t share edits. When a column definition depends on a formatter, register `Formatter` before reading it to initialize `ColumnDefs`.

## Intercept changes and publish custom events

The spelling matters. For `prop1`, capitalize the first letter after `before` to get `beforeProp1Change`. The notification after a successful change is `prop1Change`. This example expects a div with ID `mydiv`.

```js
YAHOO.example.MyClass.prototype.someMethod = function () {
  this.fireEvent('myCustomEvent', {
    instance: this, el: this.get('element'), hello: 'hello world'
  })
}

YAHOO.util.Event.onDOMReady(function () {
  var my = new YAHOO.example.MyClass('mydiv', { prop1: 5, writeOnceProp: 5 })
  my.subscribe('beforeProp1Change', function (args) {
    return args.newValue !== 5
  })
  my.subscribe('prop1Change', function (args) {
    alert(args.prevValue + ' -> ' + args.newValue)
  })
  my.subscribe('myCustomEvent', function (args) { alert(args.hello) })

  my.set('prop1', 10)
  my.set('prop1', 5) // vetoed, my.get('prop1') still returns 10
  my.someMethod()
})
```

## Inherit a class or copy methods

For a subclass, repeat the constructor pattern with `MyClass` as the parent.

```js
YAHOO.example.MySecondClass = function (el, config) {
  YAHOO.example.MySecondClass.superclass.constructor.call(this, el, config)
}
YAHOO.extend(YAHOO.example.MySecondClass, YAHOO.example.MyClass)
```

For two independent subclasses of `Element`, I also tried `YAHOO.lang.augmentProto(YAHOO.example.MySecondClass, YAHOO.example.MyClass)`. That copies prototype members onto the recipient. It doesn’t run the source constructor, so a copied method can’t assume its initialization ran.

[Original YAHOO.lang reference](http://developer.yahoo.com/yui/docs/YAHOO.lang.html)
