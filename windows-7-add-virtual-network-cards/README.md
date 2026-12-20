# Add a Microsoft Loopback Adapter on Windows 7

I used the legacy hardware wizard to create a virtual network interface with its own address.

1. Run `hdwwiz.exe` from an elevated command prompt.
2. Choose **Install the hardware that I manually select from a list** and then **Network adapters**.
3. Select **Microsoft** and **Microsoft Loopback Adapter**. Finish the wizard.
4. Open `ncpa.cpl` and assign an unused address in the new adapter’s IPv4 properties.

Check `ipconfig` for the new interface before binding a local site to its address.
