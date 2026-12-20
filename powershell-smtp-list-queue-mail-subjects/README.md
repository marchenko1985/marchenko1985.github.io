# Group queued IIS SMTP messages by subject category

Queue length told me how many emails were waiting. To find which kind of notification filled the queue I read the subject headers from the local EML files through Windows CDO. I grouped personalized Russian and Ukrainian subjects by stable phrases so names and vacancy titles stayed out of the report.

```powershell
$categories = foreach ($file in Get-ChildItem 'C:\inetpub\*\Queue\*.EML' -File) {
    $stream = New-Object -ComObject ADODB.Stream
    $message = New-Object -ComObject CDO.Message
    try {
        $stream.Open()
        $stream.LoadFromFile($file.FullName)
        $message.DataSource.OpenObject($stream, '_Stream')
        switch -Regex ($message.Subject) {
            'новые вакансии' { 'Job digest'; break }
            'пригласила вас на собеседование' { 'Interview invitation'; break }
            'відмовила вам у співбесіді' { 'Interview declined'; break }
            'нові повідомлення в чаті' { 'Chat notification'; break }
            default { 'Other' }
        }
    } catch {
        'Unreadable or already sent'
    } finally {
        if ($stream.State) { $stream.Close() }
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($message)
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($stream)
    }
}
$categories | Group-Object | Sort-Object Count -Descending | Select-Object Count, Name
```

These are representative patterns from the original classifier. A file can disappear while the SMTP service is delivering it. Sample a subset first on a busy server. This is a moving snapshot, so totals may differ from the queue counter.
