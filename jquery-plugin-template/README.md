# Dispatch jQuery plugin methods and emit a custom event

I wanted `myPlugin(options)` to initialize each element and `myPlugin('hi')` to call a method. The first version mutated one shared settings object. Copy the defaults per element so initializing a second selection doesn’t change the first.

```js
;(function ($) {
  var defaults = { location: 'top', 'background-color': 'blue', name: 'guest' }

  var methods = {
    init: function (options) {
      return this.each(function () {
        $(this).data('myPlugin', $.extend({}, defaults, options))
      })
    },
    hi: function () {
      return this.each(function () {
        var settings = $(this).data('myPlugin')
        if (settings) $(this).trigger('hiEvent', [{ name: settings.name }])
      })
    }
  }

  $.fn.myPlugin = function (method) {
    if (typeof method === 'string' && Object.prototype.hasOwnProperty.call(methods, method)) {
      return methods[method].apply(this, Array.prototype.slice.call(arguments, 1))
    }
    if (method == null || typeof method === 'object') return methods.init.call(this, method)
    $.error('Unknown myPlugin method: ' + method)
  }
})(jQuery)

jQuery(function ($) {
  $('#m1').myPlugin({ name: 'mac' }).on('hiEvent', function (event, data) {
    alert(data.name)
  }).myPlugin('hi')
})
```

Returning `this.each(...)` keeps the chain intact. The revised listener uses `.on`, available since jQuery 1.7. For a plugin that needs a lifecycle and option updates, see the [jQuery UI widget example](../jquery-ui-widget-plugin/README.md).
