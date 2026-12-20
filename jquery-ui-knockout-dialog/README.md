# Pass a Knockout model to a jQuery UI dialog’s Save callback

This extends the [callback dialog](../jquery-ui-dialog-callback/README.md) with a model constructor. The widget creates a model, stores references to the element and dialog, then scopes `ko.applyBindings` to the dialog element. Save receives that instance and can return `false` to keep editing.

The dialog must own its binding root. Binding the same element from a parent model too can cause a duplicate-binding error. If the same node will be reused after destruction, dispose of the bindings the widget created.

```js
;(function ($) {
  $.widget('mac.knockoutdialog', $.ui.dialog, {
    options: {
      model: function () {},
      callback: function (model) {
        return true
      },
      saveButtonText: 'Save',
      cancelButtonText: 'Cancel'
    },
    _create: function () {
      if (this.options.buttons.length === 0) {
        if (this.options.saveButtonText) {
          this.options.buttons.push({
            text: this.options.saveButtonText,
            click: function () {
              if ($(this).knockoutdialog('option', 'callback')($(this).knockoutdialog('option', 'model'))) {
                $(this).knockoutdialog('close')
              }
            }
          })
        }

        if (this.options.cancelButtonText) {
          this.options.buttons.push({
            text: this.options.cancelButtonText,
            click: function () {
              $(this).knockoutdialog('close')
            }
          })
        }
      }

      $.ui.dialog.prototype._create.call(this)

      this.options.model = new this.options.model()
      this.options.model.element = this.element
      this.options.model.dialog = this
      ko.applyBindings(this.options.model, this.element[0])
    },
    destroy: function () {
      $.ui.dialog.prototype.destroy.call(this)
    },
    _setOption: function () {
      $.ui.dialog.prototype._setOption.apply(this, arguments)
    }
  })
})(jQuery)
```

## Example page

```html
<!DOCTYPE html>
<html>
  <head>
    <title>ko</title>
    <link rel="stylesheet" href="components/jquery-ui/themes/base/jquery.ui.all.css" />
  </head>
  <body>
    <div id="dlg">
      <p><input type="text" data-bind="value: name, valueUpdate: 'afterkeyup'" /></p>
      <p data-bind="text: name"></p>
    </div>
    <script type="text/javascript" src="components/jquery/jquery.js"></script>
    <script type="text/javascript" src="components/jquery-ui/ui/jquery-ui.custom.js"></script>
    <script type="text/javascript" src="components/knockout/build/output/knockout-latest.debug.js"></script>

    <script type="text/javascript" src="js/jquery.ui.knockoutdialog.js"></script>
    <script type="text/javascript" src="js/jquery.ui.knockoutdialog.js"></script>

    <script type="text/javascript">
      $('#dlg').knockoutdialog({
        model: function () {
          this.name = ko.observable()
        },
        callback: function (model) {
          return model.name().length > 0
        }
      })
      // $('#dlg').knockoutdialog('option', 'model').name('Hello'); // access model
      // $('#dlg').knockoutdialog('option', 'model').element.knockoutdialog('close'); // access dialog from model
      // $('#dlg').knockoutdialog('option', 'model').dialog.close(); // access dialog from model
    </script>
  </body>
</html>
```
