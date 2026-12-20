# Docker NuGet Octopus

```bash
docker run -it --rm mono bash
```

```bash
mozroots --import --sync
nuget update -self
```

```bash
cd ~
mkdir acme
cd acme
touch styles.css
vim styles.css
touch acme.nuspec
vim acme.nuspec
```

```xml
<?xml version="1.0" encoding="utf-8"?>
<package xmlns="[http://schemas.microsoft.com/packaging/2010/07/nuspec.xsd](http://schemas.microsoft.com/packaging/2010/07/nuspec.xsd)">
    <metadata>
        <id>acme</id>
        <version>1.0.0</version>
        <title>acme</title>
        <authors>AlexandrM</authors>
        <requireLicenseAcceptance>false</requireLicenseAcceptance>
        <description>sample</description>
    </metadata>
    <files>
        <file src="styles.css" />
    </files>
</package>
```

```bash
nuget pack acme.nuspec # will produce acme.1.0.0.nupkg
nuget push acme.1.0.0.nupkg -ApiKey API-XXXXXXXXXXXXXX -Source [http://octopus.rabota.ua:58082/nuget/packages](http://octopus.rabota.ua:58082/nuget/packages)
```

you can replace existing package by adding `?replace=true` to end of source
