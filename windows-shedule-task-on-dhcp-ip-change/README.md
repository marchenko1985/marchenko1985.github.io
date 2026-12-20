# Trigger a Windows scheduled task from a DHCPv6 client event

I wanted to rerun my [local IIS setup](../powershell-iis-mass-site-bindings-change-ip/README.md) after a network change. In Task Scheduler I selected **New Trigger → On an event → Basic**. The original screenshot records these settings.

| Setting | Value |
| --- | --- |
| Log | Microsoft-Windows-DHCPv6 Client Events/Admin |
| Source | DHCPv6-Client |
| Event ID | 1006 |

![Russian Task Scheduler dialog with DHCPv6-Client event 1006 selected](17.png)

The screenshot documents the trigger I configured. It doesn’t demonstrate that the event fires on an IPv4 lease change. Check Event Viewer during an actual address change on the target machine and compare the current address with the previous one before running any update.
