# Compare IIS SMTP queue depth and message rates across servers

I needed to see whether incoming mail outpaced delivery on a particular virtual SMTP server. In Windows PowerShell the WMI instance name supplies the numeric ID used in the counter path. Sample all three counters together.

```powershell
$servers = 'mail01', 'mail02'
$items = Get-WmiObject -ComputerName $servers -Class IISSmtpServerSetting `
    -Namespace 'ROOT\MicrosoftIISv2' | Where-Object ServerAutoStart
foreach ($item in $items) {
    $server = $item.PSComputerName
    $id = $item.Name.Split('/')[1]
    $paths = 'Remote Queue Length','Messages Received/sec','Messages Sent/sec' |
        ForEach-Object { "\\$server\SMTP Server(SMTP $id)\$_" }
    Get-Counter -Counter $paths -SampleInterval 1 -MaxSamples 5 |
        Select-Object -ExpandProperty CounterSamples |
        Group-Object Path | ForEach-Object {
            [pscustomobject]@{
                Path = $_.Name
                Mean = ($_.Group | Measure-Object CookedValue -Average).Average
            }
        }
}
```

Queue length is a count. Received and sent are rates. A growing queue across several windows is more informative than a single high sample. Auto-start identifies configured instances and does not prove they are running.
