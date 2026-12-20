# Read IIS Log Parser results into a C# DataSet

Reference `LogParser.dll` and import `MSUtil`, `System` and `System.Data`. Pass the SQL string from an [IISW3C query](../iis-log-parser/README.md) without the command-line switches.

Copy the column types before reading the first record. This keeps the schema even for an empty result and avoids converting numeric values to strings and back through the current locale.

```csharp
DataSet ds = parseLog(@"SELECT TOP 10 c-ip AS IP, COUNT(*) AS RequestsCount FROM C:\Users\mac\Desktop\ex100811\ex100811.log GROUP BY c-ip ORDER BY RequestsCount DESC");

private DataSet parseLog(string query) {
    LogQueryClassClass logParser = new LogQueryClassClass();
    COMIISW3CInputContextClassClass iisLog = new COMIISW3CInputContextClassClass();

    ILogRecordset rsLP = null;
    ILogRecord rowLP = null;

    rsLP = logParser.Execute(query, iisLog);

    try
    {
        DataTable tab = new DataTable("Results");

        // copy schema
        for (int i = 0; i < rsLP.getColumnCount(); i++)
        {
            DataColumn col = new DataColumn();
            col.ColumnName = rsLP.getColumnName(i);
            switch (rsLP.getColumnType(i)) {
                case 1:
                    col.DataType = Type.GetType("System.Int32");
                    break;
                case 2:
                    col.DataType = Type.GetType("System.Double");
                    break;
                case 4:
                    col.DataType = Type.GetType("System.DateTime");
                    break;
                default:
                    col.DataType = Type.GetType("System.String");
                    break;
            }
            tab.Columns.Add(col);
        }

        // Preserve numbers, timestamps and missing fields.
        while (!rsLP.atEnd())
        {
            rowLP = rsLP.getRecord();
            DataRow row = tab.NewRow();
            for (int i = 0; i < rsLP.getColumnCount(); i++)
                row[i] = rowLP.getValue(i) ?? DBNull.Value;

            tab.Rows.Add(row);
            rsLP.moveNext();
        }

        DataSet ds = new DataSet();
        ds.Tables.Add(tab);
        return ds;
    }
    finally
    {
        rsLP.close();
    }
}
```
