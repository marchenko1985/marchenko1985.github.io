# Use a Google Sheet as the editable product list for a small service

Only a few people needed to edit the catalog. A shared sheet provided the editing interface. The [Node and Express demo](server.mjs.txt) uses a `products` tab with a header in row 1 and SKU, name and price in A:C.

Use a scratch spreadsheet shared only with the intended editors and application identity. Set `SPREADSHEET_ID` to the document ID and `SHEET_ID` to the numeric gid of the products tab. Verify both before testing writes. The revised example uses Application Default Credentials and listens on loopback. It has no application authentication.

| Operation | Sheets API detail |
| --- | --- |
| List or find by SKU | `values.get` with `UNFORMATTED_VALUE` returns numeric prices |
| Create | `values.append` with `RAW` avoids interpreting text as formulas |
| Replace | `values.update` uses one-based A1 row numbers |
| Delete | `batchUpdate` uses a zero-based, half-open row range and the numeric tab ID |

Looking up a missing SKU returns index -1. Guard it and protect row zero before updating or deleting. A second editor can sort the sheet between lookup and mutation, so even a successful lookup is unsafe for concurrent writes. Restrict the demo to one writer and unique SKUs. Use transactional storage when correctness depends on those constraints.

[Dependencies](dependencies.txt) · [Sheets API examples](https://github.com/googleworkspace/node-samples/tree/main/sheets/snippets)
