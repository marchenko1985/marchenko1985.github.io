# Show the inputs behind a calculated Ext JS grid cell

The `cust` field is the sum of `hdn1` and `hdn2`. In Ext JS 3 I displayed the sum in the grid and exposed the inputs in a QuickTip and a click dialog. Keep the numeric sum in the store so sorting and filtering see it. With remote sorting, the server must understand that field too.

This version uses the grid’s `cellclick` event to avoid putting the message inside an inline JavaScript attribute. The sample expects numeric inputs and local check and cancel icons.

```js
Ext.QuickTips.init()

function details(record) {
  var sum = Number(record.get('cust'))
  var icon = sum > 5 ? 'check.gif' : 'cancel.gif'
  return '<img alt="" src="' + icon + '"><br>' +
    'hdn1: ' + Number(record.get('hdn1')) + '<br>' +
    'hdn2: ' + Number(record.get('hdn2')) + '<br>' +
    '<b>Sum:</b> ' + sum
}

function cust(value, meta, record) {
  meta.attr = 'ext:qtip="' + Ext.util.Format.htmlEncode(details(record)) + '"'
  return String(Number(value))
}

// After constructing the grid with renderer: cust on the cust column
grid.on('cellclick', function (grid, row, column) {
  if (grid.getColumnModel().getDataIndex(column) !== 'cust') return
  Ext.MessageBox.alert('Sum', details(grid.getStore().getAt(row)))
})
```

The [local filtering demo](../extjs-grid-filter/README.md) shows how the data is populated.
