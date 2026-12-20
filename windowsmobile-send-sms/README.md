# Sending an SMS through Pocket Outlook on Windows Mobile

This was a .NET Compact Framework application on Windows Mobile. It required the device SDK, a working messaging account and a phone with SMS service. The references below belong to that platform.

`Send()` submits the message to the messaging subsystem. The success dialog confirms submission only. A delivery receipt would be separate. Replace the placeholder with an authorized test number before using a device.

## References

```
Microsoft.WindowsMobile
Microsoft.WindowsMobile.PocketOutlook
```

## Code

```csharp
using Microsoft.WindowsMobile.PocketOutlook;

try
{
    SmsMessage sms = new SmsMessage();
    sms.Body = "hello world";
    sms.To.Add(new Recipient("<TEST_NUMBER>"));
    sms.Send();
    MessageBox.Show("Message submitted");
}
catch (Exception ex)
{
    MessageBox.Show(ex.Message);
}
```
