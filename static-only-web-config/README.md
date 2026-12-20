# Clear inherited ASP.NET handlers for an IIS 6 static directory

On my IIS 6 installation I converted a UNC-backed virtual directory to an application to configure separate access credentials. It then inherited the parent ASP.NET application’s handlers and assemblies.

This .NET Framework 4 configuration shows what I cleared. It also clears managed modules, potentially including authorization. Use it only to understand the old configuration. Enforce read access and allowed file types separately in IIS and on the share.

```xml
<?xml version="1.0" encoding="utf-8"?>

<configuration>
	<system.web>
		<compilation>
			<assemblies>
				<!-- remove any parent applications assemblies -->
				<clear/>
			</assemblies>
		</compilation>
		<httpModules>
			<!-- remove all modules -->
			<clear/>
		</httpModules>
		<httpHandlers>
			<!-- remove all handlers -->
			<clear/>
			<!-- add default handler to process requests -->
			<add path="*" verb="GET,HEAD" type="System.Web.DefaultHttpHandler" validate="True" />
		</httpHandlers>
	</system.web>
</configuration>
```

I looked up the default handler in this machine-level file.

```text
C:\Windows\Microsoft.NET\Framework\v4.0.30319\Config\web.config
```
