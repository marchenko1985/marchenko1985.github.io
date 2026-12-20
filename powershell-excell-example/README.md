# Writing a cell and saving an Excel workbook from PowerShell

This uses the desktop Excel COM server on Windows. Excel indexes both worksheets and cells starting at 1, so `Cells.Item(1, 1)` is A1 on the first sheet.

```powershell
$path = Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'hello.xlsx'
if (Test-Path -LiteralPath $path) { throw "File exists: $path" }

$excel = New-Object -ComObject Excel.Application
$book = $null
try {
    $excel.Visible = $true
    $book = $excel.Workbooks.Add()
    $sheet = $book.Worksheets.Item(1)
    $sheet.Cells.Item(1, 1).Value2 = 'Hello world'
    $book.SaveAs($path, 51)
} finally {
    if ($book) { $book.Close($false) }
    $excel.Quit()
}
```

Format 51 selects an Open XML workbook (`.xlsx`). For the original Excel 97–2003 format, use 56 with a `.xls` filename. Changing the extension alone can leave Excel warning about a format mismatch.
