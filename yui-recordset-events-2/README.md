# YUI 2 RecordSet event names for single-row changes

| RecordSet call | Event used in the example |
| --- | --- |
| `addRecord(record)` | `recordAddEvent` |
| `deleteRecord(0)` | `recordDeleteEvent` |
| `updateRecordValue(0, 'value', 'hello world')` | `recordValueUpdateEvent` |

The original example called `createEvent` and `subscribe` on the same RecordSet before making changes. To observe a field edit, make the change through `updateRecordValue` instead of assigning to the original array.

See the [complete YUI 2.8.0r4 demo](../yui-recordset-events/README.md) for the handlers and test data.
