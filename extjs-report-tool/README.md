# Build several Ext JS sales reports on one ASP.NET grid reader

I built this prototype for the sales team at rabota.ua. The reports had different columns and filters but repeated the same paging, sorting, dictionary lookups, error handling and export. I moved that repetition into shared stores and grids on the client and a `GridReader` around a stored procedure on the server.

![Original Ext JS sales reporting interface](110.png)

## What a new report supplied

The page showed a loader while it fetched Ext JS, the UX extensions, TDGi.iconMgr for the FamFamFam icons and the application scripts. `init.js` set up navigation, a report panel and an error log. Each report script registered a button in `REPORT_BUTTONS`. Loading the report scripts before the ready callback mattered because the viewport used that list.

- `LoggableStoreBase` collected exceptions for a common log. `DictionaryBase` loaded lookups for cities, branches and managers.
- `ReportBase` enabled remote sorting and loaded the first 20 rows. `ReportGridBase` handled the toolbar and paging.
- Individual reports chose a URL, field names, filters and renderers. The display label for a city could come from a dictionary while the filter still used its ID.

Here is the original store configuration. It assumes the application’s base class and `_DEFAULT_PERPAGE`.

```js
var ReportBase = Ext.extend(LoggableStoreBase, {
  constructor: function () {
    Ext.apply(this, {
      reader: new Ext.data.JsonReader(),
      autoDestroy: true,
      sortInfo: {
        field: 'NotebookID',
        direction: 'ASC'
      },
      writer: new Ext.data.JsonWriter({
        encode: true,
        writeAllFields: true
      }),
      autoSave: true,
      batch: false,
      remoteSort: true,
      autoLoad: {
        params: {
          start: 0,
          limit: _DEFAULT_PERPAGE
        }
      }
    })
    ReportBase.superclass.constructor.apply(this, arguments)
  }
})
Ext.reg('ReportBase', ReportBase)
```

## The contract between the handler and SQL Server

The `.ashx` handler supplied a connection string, procedure name, ID column and current request. The reader [derived the procedure parameters](../../03/asp-net-list-storedprocedure-params/README.md) and mapped them by convention.

| Request | Procedure input |
| --- | --- |
| `start` and `limit` | `StartRowIndex` and `MaximumRows` |
| `sort` and `dir` | `SortField` and `SortDirection` |
| Number or date filter | Field name plus `From`, `To` or `Equal` |
| Boolean filter | Same field name |
| List filter | String parameter with a trailing `s` removed for the lookup |

For example, `PriceFrom` used the lower bound of `Price`. This made naming part of the interface. A string field that happened to end in `s` could be misidentified as a list. Validate sort fields and directions against the report definition before passing them on.

The procedure had to return **two result sets**. The first held the requested page, the second the total number of matching records before pagination. The grid could display rows but calculate the wrong page count if the second result contained the page size.

```csharp
            this.da.Fill(this.ds);

            var response = new
            {
                total = Convert.ToInt32(ds.Tables[1].Rows[0][0]),
                success = true,
                message = "ok",
                metaData = new ExtJs.MetaData(ds.Tables[0], this.id_column_name, this.sort, this.dir),
                data = ds.Tables[0]
            };
            return Newtonsoft.Json.JsonConvert.SerializeObject(response);
```

The smaller [metadata generator](../../02/asp-net-extjs-store-response-generator/README.md) builds similar metadata from a typed list. Here the first table supplied the schema.

## Export was a separate execution path

When the query contained `excel`, the reader reset the start to zero, raised the maximum to 100,000 and passed the first table to `ExcelHelper` for download as `report.xls`. This was a capped export. A larger result could be truncated even when the grid showed the correct total.

The original implementation triggered the export inside `ToString()`, which made formatting a response perform file I/O. Keep export explicit if reusing this design. The stored procedures, application dictionaries, `FilterParams` and spreadsheet helper aren’t included, so this is a record of the integration contract.


The archived [GridReader.cs](GridReader.cs) and [TypeConverter.cs](TypeConverter.cs) retain the original implementation, including the export branch and the legacy JavaScript date converter. The shorter JSON excerpt above uses the serializer’s default date handling.
