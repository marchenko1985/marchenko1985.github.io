# Keeping Ext JS RowEditor display values out of the record

In the legacy `RowEditor.js` plugin, a read-only column used `Ext.form.DisplayField`. Editing a row exposed the raw value because the field skipped the grid's renderer. Rendering it on entry fixed the display but introduced a second problem. Saving could write the formatted value back into the record.

Inside the column loop in `startEditing`, apply the renderer only to columns without an editor.

```js
var column = cm.getColumnById(cm.getColumnId(i));
var val = this.preEditValue(record, cm.getDataIndex(i));
var f = fields[i];

if (!column.getEditor()) {
    val = column.renderer.call(column, val, {}, record);
}
f.setValue(val);
this.values[f.id] = Ext.isEmpty(val) ? '' : val;
```

Inside the save loop in `stopEditing`, skip hidden and read-only columns before the existing write-back logic.

```js
var column = cm.getColumnById(cm.getColumnId(i));
if (cm.isHidden(i) || !column.getEditor()) {
    continue;
}
var dindex = cm.getDataIndex(i);
// Keep the plugin's existing dataIndex check and record update here.
```

A useful regression test is a numeric status rendered as a label. Edit a different field and save. The status should still be numeric in the record. This excerpt assumes the renderer only needs the value, metadata and record.
