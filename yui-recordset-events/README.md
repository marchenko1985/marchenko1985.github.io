# Track dynamic form rows with YUI 2 RecordSet

I used `YAHOO.widget.RecordSet` to wrap an array when I didn’t know how many rows a form would need. This YUI 2.8.0r4 example explicitly creates each event before subscribing and dumps the callback argument so you can see what changed.

Try deleting the first record and then changing index zero. The update now applies to `keyword2`. Keep a separate ID if the server needs to identify the row after a deletion.

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
  <head>
    <meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/yahoo-dom-event/yahoo-dom-event.js"></script>
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/element/element-min.js"></script>
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/datatable/datatable-min.js"></script>
    <script type="text/javascript">
      YAHOO.namespace('example')

      YAHOO.example.Data = [
        { id: 1, value: 'keyword1' },
        { id: 2, value: 'keyword2' },
        { id: 3, value: 'keyword3' },
        { id: 4, value: 'keyword4' }
      ]

      YAHOO.example.myRecordSet = new YAHOO.widget.RecordSet(YAHOO.example.Data)

      YAHOO.example.myRecordSet.createEvent('recordDeleteEvent')
      YAHOO.example.myRecordSet.subscribe('recordDeleteEvent', function (oArgs) {
        alert('recordDeleteEvent\r\n' + YAHOO.lang.dump(oArgs))
      })

      YAHOO.example.myRecordSet.createEvent('recordAddEvent')
      YAHOO.example.myRecordSet.subscribe('recordAddEvent', function (oArgs) {
        alert('recordAddEvent\r\n' + YAHOO.lang.dump(oArgs))
      })

      YAHOO.example.myRecordSet.createEvent('recordValueUpdateEvent')
      YAHOO.example.myRecordSet.subscribe('recordValueUpdateEvent', function (oArgs) {
        alert('recordValueUpdateEvent\r\n' + YAHOO.lang.dump(oArgs))
      })

      function showRecordsInRecordSet() {
        alert(YAHOO.lang.dump(YAHOO.example.myRecordSet.getRecords()))
      }
      function deleteRecordByIndex(index) {
        YAHOO.example.myRecordSet.deleteRecord(index)
      }
      function addRecord() {
        var r = new YAHOO.widget.Record()
        r.setData('id', 5)
        r.setData('value', 'hello')
        YAHOO.example.myRecordSet.addRecord(r)
      }
      function changeRecord() {
        YAHOO.example.myRecordSet.updateRecordValue(0, 'value', 'hello world')
      }
    </script>
  </head>
  <body>
    <a href="javascript:void(0)" onclick="showRecordsInRecordSet()">show records</a><br />
    <a href="javascript:void(0)" onclick="deleteRecordByIndex(0)">delete first record</a><br />
    <a href="javascript:void(0)" onclick="addRecord()">add record</a><br />
    <a href="javascript:void(0)" onclick="changeRecord()">change record</a>
  </body>
</html>
```

The Yahoo CDN references are historical. The [event reference](../yui-recordset-events-2/README.md) lists the three mutations separately.
