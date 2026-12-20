# Waiting for jQuery in a PowerShell-driven Internet Explorer session

The 2010 experiment used the Windows `InternetExplorer.Application` COM object to open a page, add jQuery 1.4.2 and hide the links. It waited for navigation to finish, then immediately tried to use the downloaded script. Those are two different waits.

Here is the relevant part of the old automation, with a **local test page** and a local copy of jQuery beside it. The JavaScript callback runs after the script loads. Creating a script node also avoids replacing the entire body and losing event handlers.

```powershell
$ie = New-Object -ComObject InternetExplorer.Application
$ie.Visible = $true
$ie.Navigate2('http://localhost:8000/test.html')
$deadline = (Get-Date).AddSeconds(15)
while ($ie.Busy -or $ie.ReadyState -ne 4) {
    if ((Get-Date) -gt $deadline) { throw 'Navigation timed out' }
    Start-Sleep -Milliseconds 100
}

$script = @'
var s = document.createElement("script");
s.onload = function () { window.jQuery("a").hide(); };
s.src = "jquery.min.js";
document.body.appendChild(s);
'@
$ie.Document.parentWindow.execScript($script, 'JavaScript')
```

This assumes an IE document mode that supports `script.onload`. The single-quoted here-string passes JavaScript through without PowerShell interpolation. Close the browser with `$ie.Quit()` after inspection. Internet Explorer desktop automation is now a legacy environment.
