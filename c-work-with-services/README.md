# Listing and restarting Windows services from C#

The original Windows Forms utility used `ServiceController` from `System.ServiceProcess` on .NET Framework. Enumerate the local services to find the service name to pass to the controller. It can differ from the display name.

```csharp
var names = new StringBuilder();
foreach (ServiceController service in ServiceController.GetServices())
{
    using (service)
        names.AppendLine(service.ServiceName);
}
textBox1.Text = names.ToString();
```

For a running service, wait for it to stop before starting it again. The original waits had no timeout. A bounded wait makes a stalled transition visible to the caller.

```csharp
using (var service = new ServiceController(serviceName))
{
    var timeout = TimeSpan.FromSeconds(30);
    service.Stop();
    service.WaitForStatus(ServiceControllerStatus.Stopped, timeout);
    service.Start();
    service.WaitForStatus(ServiceControllerStatus.Running, timeout);
}
```

These calls block. Keep them off the UI thread and check the actual service status after a timeout. Stopping a service can also stop dependent services.

The original application requested elevation in its manifest. Listing services and controlling a particular service require different permissions. Check the service's access rights before requiring elevation for the entire application.

```xml
<requestedExecutionLevel level="requireAdministrator" uiAccess="false" />
```
