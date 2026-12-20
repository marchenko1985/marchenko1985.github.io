# Pack a CSS file for Octopus Deploy with NuGet in Docker

I used Mono to package static assets without a Visual Studio project. Put `styles.css` and `acme.nuspec` in a mounted working directory so the package survives container exit.

```xml
<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://schemas.microsoft.com/packaging/2010/07/nuspec.xsd">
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
docker run --rm -it -v "$PWD:/work" -w /work mono bash
# Inside the container with the NuGet CLI installed
nuget pack acme.nuspec
nuget push acme.1.0.0.nupkg -Source "$OCTOPUS_FEED" -ApiKey "$OCTOPUS_API_KEY"
```

Supply the feed and key inside the container for the push. The Octopus feed I used accepted `?replace=true` on the source URL. Incrementing the version makes a release easier to reproduce.
