# Selecting a C# method overload by reflection

The three calls select `Generate()`, `Generate(int)` and `Generate(int, int)` by inspecting the arguments at runtime. Only the first method is on `IGenerator`. This is a reflection-based factory, despite the original “Abstract Factory” title.

The demo assumes the type is in the same namespace as `Number`, has a default constructor and receives non-null arguments with a matching overload. Keep the type names under application control. For a fixed set of generators, an explicit lookup makes these constraints easier to see.

`Random.Next` excludes the upper bound. This version uses 10 for a decimal digit. The original 9 excluded the digit 9. Sharing the generator avoids repeatedly seeding it in quick succession on older .NET Framework versions. The sample runs on one thread.

```csharp
using System;
using System.Collections.Generic;
using System.Text;
using System.Reflection;

namespace ConsoleApplication1
{
    class Program
    {
        static void Main(string[] args)
        {

            Console.WriteLine(Factory.Generate("Number"));
            Console.WriteLine(Factory.Generate("Number", 1000));
            Console.WriteLine(Factory.Generate("Number", 5000, 5100));

            Console.ReadKey();
        }
    }

    interface IGenerator
    {
        string Generate();
    }

    class Number : IGenerator
    {
        private static readonly Random rnd = new Random();

        public string Generate()
        {
            return Generate(0, 10);
        }

        public string Generate(int max)
        {
            return Generate(0, max);
        }

        public string Generate(int min, int max)
        {
            return rnd.Next(min, max).ToString();
        }
    }

    class Factory
    {
        public static string Generate(string type, params object[] args)
        {
            Assembly assembly = Assembly.GetAssembly(typeof(Number));
            Type generatorType = assembly.GetType(typeof(Number).Namespace + "." + type);

            Type[] argTypes = new Type[args.Length];
            for (int i = 0; i < args.Length; i++)
            {
                argTypes[i] = args[i].GetType();
            }

            MethodInfo mi = generatorType.GetMethod("Generate", argTypes);
            IGenerator Generator = (IGenerator)Activator.CreateInstance(generatorType);

            return mi.Invoke(Generator, args).ToString();
        }
    }
}
```
