# Resolve a namespace-qualified type in a classic ASP.NET application

I had a name such as `RabotaUA.Entity.Model.SaleCompanyInfo` without its assembly name. Search the assemblies already loaded into this AppDomain. The lookup is case-sensitive and returns the first match, or null if the defining assembly hasn’t loaded.

```csharp
public class Tmp
{
    public static Type StringToType(string typeName)
    {
        foreach (System.Reflection.Assembly assembly in AppDomain.CurrentDomain.GetAssemblies() /*AssemblyLocator.GetAssemblies()*/)
        {
            Type foundType = assembly.GetType(typeName);

            if (foundType != null)
                return foundType;
        }
        return null;
    }
}
```

## Include assemblies referenced by ASP.NET

The alternative `AssemblyLocator.GetAssemblies()` uses `System.Web.Compilation.BuildManager`. Its second list intersects those references with DLLs in the application’s bin folder. This assumes managed DLLs. `AssemblyName.GetAssemblyName` can fail on native binaries and prevent the static initializer from completing.

```csharp
public static class AssemblyLocator
{
    private static readonly ReadOnlyCollection<Assembly> AllAssemblies;
    private static readonly ReadOnlyCollection<Assembly> BinAssemblies;

    static AssemblyLocator()
    {
        AllAssemblies = new ReadOnlyCollection<Assembly>(
            BuildManager.GetReferencedAssemblies().Cast<Assembly>().ToList());

        IList<Assembly> binAssemblies = new List<Assembly>();

        string binFolder = HttpRuntime.AppDomainAppPath + "bin\\";
        IList<string> dllFiles = Directory.GetFiles(binFolder, "*.dll", SearchOption.TopDirectoryOnly).ToList();

        foreach (string dllFile in dllFiles)
        {
            AssemblyName assemblyName = AssemblyName.GetAssemblyName(dllFile);

            Assembly locatedAssembly = AllAssemblies.FirstOrDefault(a =>
                AssemblyName.ReferenceMatchesDefinition(
                    a.GetName(), assemblyName));

            if (locatedAssembly != null)
            {
                binAssemblies.Add(locatedAssembly);
            }
        }

        BinAssemblies = new ReadOnlyCollection<Assembly>(binAssemblies);
    }

    public static ReadOnlyCollection<Assembly> GetAssemblies()
    {
        return AllAssemblies;
    }

    public static ReadOnlyCollection<Assembly> GetBinFolderAssemblies()
    {
        return BinAssemblies;
    }
}
```
