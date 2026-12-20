# Jquery.UI Widget example

Minimal code sample:

```js
(function ($, undefined) {
  $.widget("name.space", {
    iAmPrivate: undefined,
    options: {
      /* default options */
    },
    _iAmPrivate: function () {},
    iAmPublic: function () {},
    _create: function () {},
    _setOption: function (key, value) {
      this._super("_setOption", key, value);
    },
    destroy: function () {
      this._super("destroy");
    },
  });
})(jQuery);
```

## Links

[Widget Factory](http://ajpiano.com/widgetfactory/)

[Tips for developing jquery.ui widgets](http://www.erichynds.com/jquery/tips-for-developing-jquery-ui-widgets/)

[Coding your first jquery ui plugin](http://net.tutsplus.com/tutorials/javascript-ajax/coding-your-first-jquery-ui-plugin/)

## Example

[mac.message.html source](mac.message.html.txt)
