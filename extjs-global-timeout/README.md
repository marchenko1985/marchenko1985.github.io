# Set the default Ext JS AJAX timeout to two minutes

In Ext JS 3, set the timeout on the shared `Ext.Ajax` connection before starting requests. The unit is milliseconds. A per-request timeout can override this default, and a separately created `Ext.data.Connection` has its own settings.

```js
Ext.Ajax.timeout = 120000 //2 minutes
```
