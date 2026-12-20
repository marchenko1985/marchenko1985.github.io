# Open a desktop VoIP client from a web CRM using a Windows URI scheme

I wanted a link in the CRM to open the desktop client. The Windows registration for `mailto` showed the mechanism. My test scheme was `alert`. Visiting `alert://hello` displayed a native message box with the URI.

The scheme’s registry entry had a `URL Protocol` value and a `shell\open\command` handler. `%1` represented the complete URI. The icon was optional.

The proof of concept passed the URI through a PowerShell command. That exposes a command interpreter to arbitrary browser input. For a real client, register a dedicated executable, parse exactly one URI argument, accept only the expected scheme and destination format, and ask for confirmation before placing a call.
