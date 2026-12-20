# Redraw a jQuery UI widget when a message option changes

My jQuery UI 1.8.13 widget writes a message into `#tmp`, fires `onAfterRender` and exposes a public `sayHello` method. The old version replaced the whole `option` method. This revision overrides `_setOption` so the widget factory still handles getters and multi-option updates.

The page expects the local jQuery 1.5.1 and UI files shown below. Watch the console while changing `msg`. The last change runs the replacement callback.

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
  <head>
    <meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
    <title>Test for jQuery UI widget</title>
    <link type="text/css" href="css/ui-lightness/jquery-ui-1.8.13.custom.css" rel="stylesheet" />
    <script type="text/javascript" src="js/jquery-1.5.1.min.js"></script>
    <script type="text/javascript" src="js/jquery-ui-1.8.13.custom.min.js"></script>

    <script type="text/javascript">
      ;(function ($) {
        $.widget('mac.Example', {
          options: {
            msg: 'hello',
            onAfterRender: function (evt, data) {
              console.log('onAfterRender triggered : ' + data.theAnswer)
            }
          },

          _create: function () {
            this._render()
          },

          _render: function () {
            this.element.text(this.options.msg)
            this._trigger('onAfterRender', null, { theAnswer: 42 })
          },

          _setOption: function (key, value) {
            $.Widget.prototype._setOption.call(this, key, value)
            if (key === 'msg') this._render()
            return this
          },

          sayHello: function (saying) {
            //example of public method (private starts with underscore)
            console.log('sayHello called : ' + saying)
          }
        })
      })(jQuery)
    </script>

    <script type="text/javascript">
      jQuery(document).ready(function ($) {
        $('#tmp').Example()

        console.log($('#tmp').Example('option', 'msg')) //get option value
        $('#tmp').Example('option', 'msg', 'mac was here') //set option value
        console.log($('#tmp').Example('option', 'msg'))

        $('#tmp').Example('sayHello', 'hello world') //call public method

        $('#tmp').Example('option', 'onAfterRender', function (evt, data) {
          console.log('NEW onAfterRender triggered : ' + data.theAnswer)
        })
        $('#tmp').Example('option', 'msg', 'updated')
      })
    </script>
  </head>
  <body>
    <p>Test for jQuery UI widget</p>

    <div id="tmp"></div>

    <p>world</p>
  </body>
</html>
```

[Original widget example (Russian)](https://habr.com/ru/articles/120074/)
