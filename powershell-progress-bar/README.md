# Updating and clearing a PowerShell progress bar

Reuse one `Id` for updates to the same activity. A second ID creates a separate bar. For nested work, give the inner bar the outer bar's ID as `ParentId`.

```powershell
$total = 100
try {
    for ($i = 1; $i -le $total; $i++) {
        Start-Sleep -Milliseconds 20  # Simulate processing one item
        $percent = [int](100 * $i / $total)
        Write-Progress -Id 1 -Activity 'Search' -Status "$i of $total" -PercentComplete $percent
    }
} finally {
    Write-Progress -Id 1 -Activity 'Search' -Completed
}
```

The final call removes the bar even if the loop exits early. Progress is a separate stream, so the loop can still write results to the pipeline.
