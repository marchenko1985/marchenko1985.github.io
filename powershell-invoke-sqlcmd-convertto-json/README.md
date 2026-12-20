# Export Invoke-Sqlcmd rows as a JSON array without DataRow metadata

Serializing a raw `DataRow` included `Table`, `ItemArray` and state information. Project the columns before serialization. Capturing the pipeline in `@(...)` and passing the array with `-InputObject` preserves the array shape for zero or one row.

```powershell
$rows = @(Invoke-Sqlcmd -InputFile .\VacanciesExport.sql -ServerInstance 'localhost' -Database 'Example' -ErrorAction Stop |
    Select-Object * -ExcludeProperty ItemArray, Table, RowError, RowState, HasErrors)
ConvertTo-Json -InputObject $rows -Depth 5 | Set-Content .\vacancies.json -Encoding UTF8
```

This assumes the SqlServer module and a trusted connection. If a real column is named `Table` or `RowState`, explicitly select the required fields instead.
