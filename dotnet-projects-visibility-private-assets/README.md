# Limit transitive .NET project references with PrivateAssets

Web should call Services, which can use Repositories. A second entry point such as a Kafka consumer can share Services. To keep Web from compiling directly against repository types through the transitive dependency, I changed the reference **inside Services.csproj**.

```xml
<ItemGroup>
    <ProjectReference Include="..\Repositories\Repositories.csproj" PrivateAssets="all" />
</ItemGroup>
```

![Dependencies between entry points, services and repositories](graph.png)

The Web project calls `builder.Services.AddOrdersService()`. The registration extension lives alongside the implementation and wires up the repositories. Web can see `IOrdersService`. It cannot name `IOrdersRepository` through this reference, and `internal` keeps `OrderServiceImpl` inside its assembly. Keep repository types out of the public service API. Check runtime publish output too, since suppressing transitive assets can affect dependency delivery.

![Build diagnostics for references across the boundary](build.png)

Someone could still add a direct project reference. My original pre-build check searched the project XML as a string. A different path spelling defeated it. Check evaluated project references or use a dependency analyzer instead.

## Reading the dependency graph

Instability is outgoing dependencies divided by all incoming and outgoing dependencies. In the simplified chain Web scored 1, Services 0.5 and Repositories 0. That describes the effect of a change on callers. It says nothing about release frequency. Group types that change together and review heavily depended-on concrete components. The count of abstract types divided by all types was 1/4 in the repository example. NDepend included internal classes so its figures differed.

![NDepend view of abstraction and instability](report.png)

[Original project settings](dependencies.txt)
