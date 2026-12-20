# Sending a plain-text message through an SMTP relay in PowerShell

This short .NET example assumes an existing relay configured to accept mail from the calling machine. Replace the example host and addresses with approved test values.

```powershell
$smtp = [System.Net.Mail.SmtpClient]::new('smtp.example.com', 587)
try {
    $smtp.EnableSsl = $true
    $smtp.Send('sender@example.com', 'recipient@example.com', 'Test', 'Hello')
} finally {
    $smtp.Dispose()
}
```

`EnableSsl` here requests STARTTLS. This example supplies no authentication credentials. A relay that requires authentication will need its own configuration. A successful return means the relay accepted the message, without guaranteeing delivery to the inbox.

Microsoft [discourages SmtpClient for new development](https://learn.microsoft.com/en-us/dotnet/api/system.net.mail.smtpclient). Keep this snippet for existing relay integrations.
