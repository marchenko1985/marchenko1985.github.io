# Transform Web.config by build configuration in MSBuild

In a classic Visual Studio web project with `TransformXml` registered, use `$(Configuration)` to select `Web.Debug.config` or `Web.Release.config`. Place the condition on the target so a missing transform skips every step.

```xml
<Target Name="StageWebConfig" BeforeTargets="BeforeBuild"
        Condition="Exists('Web.$(Configuration).config')">
  <MakeDir Directories="$(IntermediateOutputPath)" />
  <TransformXml Source="Web.config"
                Transform="Web.$(Configuration).config"
                Destination="$(IntermediateOutputPath)Web.config" />
</Target>
```

The original target copied the output back over the source even when the transform was skipped. That could reuse a stale file. Have the consuming step use the staged output directly. For machine-specific settings see [selecting a transform by computer name](../../../2016/01/transform-web-config-computername/README.md).
