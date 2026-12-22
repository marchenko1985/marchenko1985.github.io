# Call a method in a .NET DLL without a project reference

I had a console application and a class library. Both declared an interface with the same method, `int Add(int a, int b)`. Could the console load the DLL from disk, create the class and call Add without referencing the library at build time?

The surprising part was that the object could add two numbers but failed the host's interface check. The two projects had each compiled their own contract.

## Reproduce it with two projects

The August 2021 experiment targeted .NET 5 and used a hard-coded Windows path. I rebuilt it with the .NET 10 SDK, renamed both interfaces from Add to IAdder and added the type check. Start in an empty directory and leave the projects independent.

```sh
dotnet new classlib -o ClassLibrary1
dotnet new console -o Host
```

Replace ClassLibrary1/Class1.cs with the library implementation.

```csharp
namespace ClassLibrary1;

public interface IAdder
{
    int Add(int a, int b);
}

public class Class1 : IAdder
{
    public int Add(int a, int b) => a + b;
}
```

Replace Host/Program.cs with the loader. The last two lines of executable code try the dynamic call that was commented out in the original.

```csharp
using System.Reflection;

var dll = Assembly.LoadFile(Path.GetFullPath(args[0]));
var type = dll.GetType("ClassLibrary1.Class1", throwOnError: true)!;
var instance = Activator.CreateInstance(type)!;

Console.WriteLine(instance is IAdder);

var method = type.GetMethod("Add", new[] { typeof(int), typeof(int) })
    ?? throw new MissingMethodException(type.FullName, "Add(int, int)");
Console.WriteLine(method.Invoke(instance, new object[] { 2, 2 }));

dynamic calculator = instance;
Console.WriteLine(calculator.Add(2, 2));

public interface IAdder
{
    int Add(int a, int b);
}
```

Run both commands from the parent directory.

```sh
dotnet build ClassLibrary1 -o ./plugin
dotnet run --project Host -- ./plugin/ClassLibrary1.dll
```

I got the following output.

```text
False
4
4
```

Assembly.LoadFile expects an absolute path. Path.GetFullPath resolves the argument against the process working directory. GetType takes the namespace-qualified type name, and Activator.CreateInstance uses the public parameterless constructor here.

The first line checks whether the instance implements the host's IAdder. It implements ClassLibrary1.IAdder instead. Even matching the namespace would still leave two separately compiled types. The second line calls a method found on the actual runtime type. The third lets the C# runtime binder find a public method using the arguments. Neither call needs the host interface. Delete that interface and the type check and both calls still work.

## Why specify the parameter types?

The original used `type.GetMethod("Add")`. Add this overload to Class1 and rebuild the library without changing the host.

```csharp
public string Add(string a, string b) => a + b;
```

With both overloads present, looking up the name alone threw `System.Reflection.AmbiguousMatchException` before Invoke ran. Specifying the two int parameters still returned 4. The dynamic call also selected the integer overload.

If the lookup succeeds but the method itself throws, inspect InnerException on TargetInvocationException. That distinguishes a failure inside the library from a missing type, constructor or method.

## When I would share the interface

For a one-off call into a trusted, self-contained managed DLL, reflection was enough. For a plugin API I would put IAdder in a small contracts assembly referenced by both projects. The host can then call a typed method without referencing the implementation. Make sure both sides use the same loaded contracts assembly. Loading a private copy in a separate context can recreate the failed type check.

For plugins with their own dependencies, see the [.NET plugin loading example](https://learn.microsoft.com/en-us/dotnet/core/tutorials/creating-app-with-plugin) using AssemblyLoadContext and AssemblyDependencyResolver. LoadFile does not automatically resolve dependencies from the plugin directory. Loading a DLL executes code with the host's permissions, so only use trusted assemblies.
