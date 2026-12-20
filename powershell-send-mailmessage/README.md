# Send an HTML test message with Windows PowerShell

I tested the same email template from a saved file and from the HTML returned by a preview endpoint. Read the file as one string to preserve line breaks.

```powershell
$html = Get-Content 'test.html' -Encoding UTF8 -Raw
Send-MailMessage -To 'recipient@example.org' -From 'sender@example.org' `
    -Subject 'Template preview' -Body $html -BodyAsHtml -Encoding UTF8 `
    -SmtpServer 'smtp.example.org'
```

For a trusted preview endpoint use `(Invoke-WebRequest -Uri $previewUrl -UseBasicParsing).Content` as the body. Relative image links can break in email. `Send-MailMessage` is obsolete and cannot guarantee a secure connection. Use a supported mail client for new integrations.
