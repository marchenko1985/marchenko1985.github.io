# Resolve constructor dependencies with Castle Windsor

`Main` needs an `ILogger` and an `INotifier`. The installer chooses concrete classes and the container supplies them to the constructor. `DoSomething` logs “Hello” and sends “World”. The original NuGet Package Manager command was `Install-Package Castle.Windsor`.

```csharp
public interface ILogger
{
    void Info(String message);
}

public interface INotifier
{
    void Notify(String message);
}

public class ConsoleLogger : ILogger
{
    public void Info(String message)
    {
        Console.Write(message);
    }
}

public class ConsoleNotifier : INotifier
{
    public void Notify(String message)
    {
        Console.Write(message);
    }
}

public class Main
{
    private ILogger logger;
    private INotifier notifier;

    public Main(ILogger logger, INotifier notifier)
    {
        this.logger = logger;
        this.notifier = notifier;
    }

    public void DoSomething()
    {
        logger.Info("Hello");
        notifier.Notify("World");
    }
}

public class RepositoriesInstaller : IWindsorInstaller
{
    public void Install(IWindsorContainer container, IConfigurationStore store)
    {
        container.Register(Component.For<Main>());
        container.Register(Component.For<ILogger>().ImplementedBy<ConsoleLogger>());
        container.Register(Component.For<INotifier>().ImplementedBy<ConsoleNotifier>());
    }
}

class Program
{
    static void Main(string[] args)
    {
        var container = new WindsorContainer();
        container.Install(FromAssembly.This());

        var main = container.Resolve<Main>();
        main.DoSomething();
    }
}
```

## Replace the installer

In the next version I registered the uppercase logger first, then scanned public classes for matching interfaces. Use this installer instead of the earlier one. Register `Main` explicitly because it has no matching `IMain` service.

```csharp
public class UpperCaseConsoleLogger : ILogger
{
    public void Info(String message)
    {
        Console.Write(message.ToUpper());
    }
}

public class RepositoriesInstaller : IWindsorInstaller
{
    public void Install(IWindsorContainer container, IConfigurationStore store)
    {
        container.Register(Component.For<Main>());
        //container.Register(Component.For<ILogger>().ImplementedBy<ConsoleLogger>());
        //container.Register(Component.For<INotifier>().ImplementedBy<ConsoleNotifier>());

        container.Register(Component.For<ILogger>().ImplementedBy<UpperCaseConsoleLogger>()); // concrete
        container.Register(Classes.FromThisAssembly().Where(type => type.IsPublic).WithService.DefaultInterfaces());
    }
}
```

When integrating the example, release resolved roots and dispose of the container at shutdown. [Castle Windsor](https://github.com/castleproject/Windsor).
