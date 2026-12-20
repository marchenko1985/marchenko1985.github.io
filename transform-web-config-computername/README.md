# Select a Web.config transform by computer name

On my development machine named `Mac` I wanted Visual Studio to apply `Web.Mac.config` after every build. MSBuild imports the Windows environment variable as `$(COMPUTERNAME)`. Nesting the file under Web.config with `DependentUpon` only changes Solution Explorer.

Here is the missing build step reconstructed for a classic web project with the Visual Studio `TransformXml` task available. Give each target its own name so another build hook cannot redefine it.

```xml
<Target Name="TransformForMachine" AfterTargets="Build"
        Condition="Exists('Web.$(COMPUTERNAME).config')">
  <Message Text="Applying Web.$(COMPUTERNAME).config" Importance="High" />
  <TransformXml Source="Web.config" Transform="Web.$(COMPUTERNAME).config"
                Destination="$(IntermediateOutputPath)Web.config" />
</Target>
```

This stages a file under `obj`. Point the deployment step at that output if needed. IIS Express still reads the original file in the project. If messages are missing, [raise MSBuild output verbosity to Normal](https://stackoverflow.com/a/3352309/1168586).

## Web.config

```xml
<?xml version="1.0" encoding="utf-8"?>
<configuration>
	<appSettings>
		<add key="Sample" value="Hello World"/> <!-- We are going change this -->
	</appSettings>
	<connectionStrings>
		<add name="Default" connectionString="Data Source=localhost;Initial Catalog=Northwind;Integrated Security=True" providerName="System.Data.SqlClient"/> <!-- And this -->
	</connectionStrings>
	<system.web>
		<compilation debug="true" targetFramework="4.5.2"/>
		<httpRuntime targetFramework="4.5.2"/>
	</system.web>
	<system.serviceModel>
		<bindings>
			<basicHttpBinding>
				<binding name="AcmeWSSoap" />
			</basicHttpBinding>
			<customBinding>
				<binding name="AcmeWSSoap12">
					<textMessageEncoding messageVersion="Soap12" />
					<httpTransport />
				</binding>
			</customBinding>
		</bindings>
		<client>
			<endpoint address="http://example.com/acme.asmx"
				binding="basicHttpBinding" bindingConfiguration="AcmeWSSoap"
				contract="ServiceReferenceSample.AcmeWSSoap" name="AcmeWSSoap" /> <!-- And this -->
		</client>
	</system.serviceModel>
</configuration>
```

## Web.Mac.config

Match settings by `key` and connection strings and service endpoints by `name`. `SetAttributes` leaves the other attributes on each element intact.

```xml
<?xml version="1.0" encoding="utf-8"?>
<configuration xmlns:xdt="http://schemas.microsoft.com/XML-Document-Transform">
	<connectionStrings>
		<add name="Default" connectionString="Data Source=127.0.0.1;Initial Catalog=Northwind;Integrated Security=True" xdt:Transform="SetAttributes" xdt:Locator="Match(name)"/>
	</connectionStrings>
	<appSettings>
		<add key="Sample" value="MAC was here" xdt:Transform="SetAttributes" xdt:Locator="Match(key)"/>
	</appSettings>
	<system.serviceModel>
		<client>
			<endpoint name="AcmeWSSoap" address="http://127.0.0.1/acme.asmx" xdt:Transform="SetAttributes" xdt:Locator="Match(name)" />
		</client>
	</system.serviceModel>
</configuration>
```
