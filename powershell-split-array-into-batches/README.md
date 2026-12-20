# Split a PowerShell array into batches without flattening the result

I needed to send 220 items in requests of at most 100. The unary comma emits each slice as one pipeline object. The outer array keeps the result consistent for zero or one batch.

```powershell
$items = @(1..220)
$size = 100
if ($size -lt 1) { throw 'Batch size must be positive' }
$batches = @(
    for ($i = 0; $i -lt $items.Count; $i += $size) {
        $last = [Math]::Min($i + $size, $items.Count) - 1
        ,($items[$i..$last])
    }
)
foreach ($batch in $batches) {
    '{0} items from {1} to {2}' -f $batch.Count, $batch[0], $batch[-1]
}
```

The batches contain 1–100, 101–200 and 201–220. Capping the final index also avoids an out-of-range access under strict mode.
