# Keep an Ext JS loading mask visible until requests finish

I used a separate `Ext.data.Connection` for requests that should mask the page. Both `requestcomplete` and `requestexception` need to release the mask. A counter handles overlapping requests so the first response doesn’t uncover the page while another request is pending.

```js
var pending = 0
function finishRequest() {
  if (pending > 0 && --pending === 0) Ext.getBody().unmask()
}

var maskingAjax = new Ext.data.Connection({
  listeners: {
    beforerequest: function () {
      if (++pending === 1) Ext.getBody().mask('Loading...')
    },
    requestcomplete: finishRequest,
    requestexception: finishRequest
  }
})

function getCompanyInfo(id) {
  maskingAjax.request({
    url: '/json/NotebookCompanyInfo/read.ashx',
    params: { NotebookId: id },
    failure: function () { alert('Request failed') },
    success: function (response) {
      var company
      try {
        company = Ext.decode(response.responseText)
      } catch (error) {
        alert('Expected JSON')
        return
      }
      // Populate the view from company here.
    }
  })
}
```

The original Web Forms page used `ResolveUrl` to account for virtual directories. The path above assumes the application runs at the site root. The counter assumes each started request produces one completion or exception. Check cancellation handling separately if requests can be aborted.
