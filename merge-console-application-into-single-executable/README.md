# Merge a .NET Framework console application with ILMerge

I wanted to distribute a console utility without shipping Newtonsoft.Json.dll separately. Run ILMerge from the Release output directory after the build. The first input supplies the entry point.

```bat
mkdir standalone
ILMerge.exe /target:exe /out:standalone\App.exe App.exe Newtonsoft.Json.dll
```

Add any other managed dependencies explicitly. A wildcard over build outputs can pick up Visual Studio hosting files such as `App.vshost.exe`. For an MSBuild `AfterBuild` step, condition it on `Release` and resolve the tool from the installed package version.

Test the staged executable away from the build directory. Keep `App.exe.config` alongside it if the program reads settings. Native libraries still need separate handling. Staging avoids deleting DLLs, XML documentation or PDBs needed by the next build.
