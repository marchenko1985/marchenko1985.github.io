# Expose methods through the jQuery UI widget factory

Registering `name.space` creates the `.space()` bridge. After initialization, `$("#demo").space("iAmPublic")` calls the public method. The bridge rejects method names beginning with an underscore. An ordinary property is still accessible on the instance.

In jQuery UI 1.9 and later, `_super` already knows the overridden method name. Put widget-specific cleanup in `_destroy`.

```js
(function ($, undefined) {
  $.widget("name.space", {
    state: undefined,
    options: {
      /* default options */
    },
    _iAmPrivate: function () {},
    iAmPublic: function () {},
    _create: function () {},
    _setOption: function (key, value) {
      this._super(key, value);
    },
    _destroy: function () {
      // Remove any markup added in _create.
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
