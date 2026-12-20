# Parse Windows hosts entries into a WinForms grid

My editor used a typed `hostsDataSet` and a grid bound to its Hosts table. It read the system hosts file, then prompted on closing if the dataset had changed.

The original save path rewrote the whole file from a regex that only captured IPv4 rows. That would lose comments, IPv6 entries and blank lines. Here’s the read step isolated from the write, with a separate preview for edited rows. The second column includes aliases and any trailing comment.

```csharp
var path = Path.Combine(Environment.SystemDirectory, @"drivers\etc\hosts");
foreach (var line in File.ReadAllLines(path))
{
    var match = Regex.Match(line, @"^\s*(\d+\.\d+\.\d+\.\d+)\s+(.+)$");
    if (match.Success)
        hostsDataSet.Hosts.AddHostsRow(match.Groups[1].Value, match.Groups[2].Value.Trim());
}
hostsDataSet.AcceptChanges();

// After editing
var preview = new List<string>();
foreach (DataRow row in hostsDataSet.Hosts.Rows)
{
    if (row.RowState != DataRowState.Deleted)
        preview.Add(string.Format("{0,-16}{1}", row[0], row[1]));
}
```

![WinForms grid showing hosts file entries](hosts.png)

The [original project](Hosts.zip) requested elevation via `requestedExecutionLevel` set to `requireAdministrator` for writing. Reading the file and preparing a preview usually don’t need elevation. Test changes on a copy and preserve unmatched lines before considering a write.
