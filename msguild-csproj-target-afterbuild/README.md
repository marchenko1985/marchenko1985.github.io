# Stage a merged .NET Framework executable after a Release build

For a console tool using NEST, the executable has to precede the managed assemblies passed to [ILMerge](../../../2016/05/merge-console-application-into-single-executable/README.md). Quote each path separately in the MSBuild item transform.

```xml
<Target Name="MergeRelease" AfterTargets="Build" Condition="'$(Configuration)' == 'Release'">
  <PropertyGroup>
    <Merger>$(SolutionDir)packages\ILMerge.2.14.1208\tools\ILMerge.exe</Merger>
  </PropertyGroup>
  <MakeDir Directories="$(TargetDir)standalone" />
  <ItemGroup>
    <MergeAssemblies Include="$(TargetPath)" />
    <MergeAssemblies Include="$(TargetDir)Elasticsearch.Net.dll;$(TargetDir)Nest.dll;$(TargetDir)Newtonsoft.Json.dll" />
  </ItemGroup>
  <Exec Command="&quot;$(Merger)&quot; /out:&quot;$(TargetDir)standalone\$(TargetFileName)&quot; @(MergeAssemblies->'&quot;%(FullPath)&quot;', ' ')" />
</Target>
```

The old target deleted every DLL, XML and PDB in the output directory. Staging keeps those files for diagnostics. I also experimented with NuGet update before every build. Restore pinned packages during builds and update versions separately for reproducibility.
