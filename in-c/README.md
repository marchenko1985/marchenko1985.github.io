# Infer a C# type from a list or keep it on a generic class

I used both patterns when generating [Ext JS store metadata](../asp-net-extjs-store-response-generator/README.md). These sketches use project-specific metadata helpers. The method only needs `typeof(T)`. The response object also keeps the typed list.

## Infer the method type argument from List<T>

```csharp
public class Json {
    public static string Convert<T>(List<T> items, int totalRecords) {
        Type type = typeof(T);
        return MetaData.Generate(type, totalRecords);
    }
}
```

At the call site

```csharp
List<SaleCompanyInfo> list = dp.GetList(10);
string response = Json.Convert(list, 10);
```

## Keep the type parameter on the class

```csharp
public class ResponseReader<T> : ResponseBase
{
    public int total;
    public MetaData metaData;
    public List<T> data;

    public ResponseReader(List<T> items, int total_rows)
    {
        this.total = total_rows;
        this.metaData = new MetaData(typeof(T));
        this.data = items;
    }
}
```

At the call site

```csharp
List<SaleCompanyInfo> list = dp.GetList(10);
ResponseReader<SaleCompanyInfo> resp = new ResponseReader<SaleCompanyInfo>(list, 10);
```
