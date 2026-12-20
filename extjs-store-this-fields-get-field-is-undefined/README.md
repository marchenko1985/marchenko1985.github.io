# Ext JS JsonStore error when sorting fields supplied by metadata

My store loaded city records from `Cities.ashx`. With local sorting I saw `this.fields.get(field) is undefined`. Enabling `remoteSort` avoided the local lookup in this setup. It also made the handler responsible for returning the requested sort order.

```js
var cityStore = new Ext.data.JsonStore({
  url: '<%= ResolveUrl("~/json/Dictionaries/Cities.ashx")%>',
  remoteSort: true,
  autoLoad: true
})
```

The original response sent `sortInfo` as a string and `direction` as a sibling. For local sorting, check that `sortInfo.field` names a declared field with the same case. Here is the corrected metadata shape with two of the original cities. The original result had 34 rows.

```json
{
  "total": 2,
  "metaData": {
    "idProperty": "Id",
    "root": "data",
    "totalProperty": "total",
    "successProperty": "success",
    "messageProperty": "message",
    "sortInfo": {
      "field": "Id",
      "direction": "ASC"
    },
    "fields": [
      {
        "name": "Id",
        "type": "number"
      },
      {
        "name": "Name",
        "type": "string"
      },
      {
        "name": "Count",
        "type": "number"
      }
    ]
  },
  "data": [
    {
      "Id": 5,
      "Name": "Винница",
      "Count": 0
    },
    {
      "Id": 30,
      "Name": "Горловка",
      "Count": 0
    }
  ],
  "success": true,
  "message": "ok"
}
```

See the [ASP.NET response generator](../asp-net-extjs-store-response-generator/README.md) for the server-side field mapping.
