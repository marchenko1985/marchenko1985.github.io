# How Selenium Grid nodes found a local hub by UDP broadcast

In my lab a Windows hub and several disposable browser VMs shared a broadcast domain. The hub IP changed between runs. I started a small UDP responder alongside Selenium. They could both use port 4444 because Selenium listened on TCP.

1. The Windows worker script or Linux guest asked for the hub over UDP.
2. The responder replied to UDP port 4444 on the requesting machine. The worker used the reply address as `SELENIUM_HUB_IP`.
3. The old Grid node registered over HTTP at `http://HOST:4444/grid/register`. The Linux guest used Vagrant provisioning and a Python helper. The Windows version used PowerShell.

The original Python helper sent a datagram before binding its receive socket. Sending can implicitly bind an ephemeral port, and a fast reply can arrive before the listener is ready. A reliable design needs the listener ready first, a timeout and a way to distinguish competing replies.

The experiment assumed one trusted hub on an isolated network. Broadcasts generally stay on one subnet and a reply does not authenticate the sender. A configured service name is simpler when the network supports it. These registration paths predate Grid 4.
