# Report file processing progress without searching the array

My original `Array.IndexOf` call searched the array on every iteration and repeated the same percentage for duplicate entries. Keep a counter instead.

```powershell
$files = @(Get-ChildItem -File)
$done = 0
foreach ($file in $files) {
    # Process the file here.
    $done++
    Write-Progress -Activity 'Processing files' -Status $file.Name `
        -PercentComplete (100 * $done / $files.Count)
}
Write-Progress -Activity 'Processing files' -Completed
```

An empty directory skips the division. The final call clears the progress display.
