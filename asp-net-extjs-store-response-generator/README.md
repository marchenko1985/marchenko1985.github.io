# Generate Ext JS store metadata from an ASP.NET handler

I kept writing the same `.ashx` response for each grid. `ResponseReader<T>` combines a typed list with its total count and builds the field descriptions once per response from `typeof(T)`. The sample returns the entire cached manager list. When paging, supply the total number of matching rows before applying the page limit.

![Relationships between the response, metadata and field factory classes](15.png)

The cache and `DataInfo` come from the original application. Use a dedicated response type because the metadata filter only controls field descriptions. Json.NET can still serialize other public properties of each row.

```csharp
using System;
using System.Collections.Generic;
using System.Linq;
using System.Web;
using RabotaUA.Model;
using ExtJs;

namespace RabotaUA.Sales.json.Manager
{
    /// <summary>
    /// Summary description for read
    /// </summary>
    public class read : IHttpHandler
    {

        public void ProcessRequest(HttpContext context)
        {
            context.Response.ContentType = "application/json";

            try
            {
                List<DataInfo> itemsList = CacheHelper.GetCachedList(CacheHelper.CachedList.ManagerList, false);
                ResponseReader<DataInfo> resp = new ResponseReader<DataInfo>(itemsList, itemsList.Count, "Id", "Id", "ASC");
                context.Response.Write(resp);
            }
            catch (Exception)
            {
                ResponseBase resp = new ResponseBase(false, "Could not load managers");
                context.Response.Write(resp);
            }
        }

        public bool IsReusable
        {
            get
            {
                return false;
            }
        }
    }
}
```

The grid still needs a column definition for each displayed field. The server regenerates the reader metadata from the row type even if the result is empty.

## Response classes

**MetaDataFieldBase**

```csharp
public class MetaDataFieldBase
{
    public string name;
    public string type;
}
```

**MetaDataFieldFactory**

```csharp
public static class MetaDataFieldFactory
{
    public static MetaDataFieldBase Create(string name, string type)
    {
        MetaDataFieldBase field = new MetaDataFieldBase();
        field.name = name;
        field.type = type;

        return field;
    }

    public static MetaDataFieldBase Create(string name, Type type)
    {
        MetaDataFieldBase field = new MetaDataFieldBase();
        field.name = name;
        field.type = TypeMapper.Convert(type);

        return field;
    }

    public static MetaDataFieldBase Create(System.Reflection.PropertyInfo info)
    {
        MetaDataFieldBase field = new MetaDataFieldBase();
        field.name = info.Name;
        field.type = TypeMapper.Convert(info.PropertyType);

        return field;
    }

    public static List<MetaDataFieldBase> CreateListFromType(Type type)
    {
        List<MetaDataFieldBase> fields = new List<MetaDataFieldBase>();

        System.Reflection.PropertyInfo[] propInfo = type.GetProperties(System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.Public);
        foreach (System.Reflection.PropertyInfo info in propInfo)
        {
            if (info.GetGetMethod() == null || info.GetIndexParameters().Length != 0) continue;
            if (info.PropertyType != typeof(decimal) && !info.PropertyType.IsPrimitive && !info.PropertyType.Equals(typeof(string)) && !info.PropertyType.Equals(typeof(DateTime))) continue;

            fields.Add(MetaDataFieldFactory.Create(info));
        }

        return fields;
    }
}
```

**TypeMapper**

```csharp
public static class TypeMapper
{
    public static string Convert(Type type)
    {
        switch (Type.GetTypeCode(type))
        {
            case TypeCode.Boolean: return "bool";

            case TypeCode.Byte:
            case TypeCode.Int16:
            case TypeCode.Int32:
            case TypeCode.Int64:
            case TypeCode.UInt16:
            case TypeCode.UInt32:
            case TypeCode.UInt64:
            case TypeCode.Decimal:
            case TypeCode.SByte:
            case TypeCode.Single:
            case TypeCode.Double: return "number";

            case TypeCode.DateTime: return "date";

            case TypeCode.Char:
            case TypeCode.String: return "string";

            //case TypeCode.Empty:
            //    break;
            //case TypeCode.Object:
            //    break;
            //case TypeCode.DBNull:
            //    break;

            default: return "string";
        }
    }
}
```

**MetaData**

```csharp
public class MetaData
{
    public string idProperty;
    public string root = "data";
    public string totalProperty = "total";
    public string successProperty = "success";
    public string messageProperty = "message";
    public object sortInfo;
    public List<MetaDataFieldBase> fields;

    public MetaData()
    {
    }

    public MetaData(Type type, string id_column_name, string order_by_column_name, string order_by_direction)
    {
        this.idProperty = id_column_name;
        this.sortInfo = new { field = order_by_column_name, direction = order_by_direction };
        this.fields = MetaDataFieldFactory.CreateListFromType(type);
    }
}
```

**ResponseBase**

```csharp
public class ResponseBase
{
    public bool success = true;
    public string message = "ok";

    public ResponseBase()
    {
        this.success = true;
        this.message = "ok";
    }

    public ResponseBase(bool success, string message)
    {
        this.success = success;
        this.message = message;
    }

    public override string ToString()
    {
        return Newtonsoft.Json.JsonConvert.SerializeObject(this, Newtonsoft.Json.Formatting.Indented);
    }
}
```

**ResponseReader**

```csharp
public class ResponseReader<T> : ResponseBase
{
    public int total;
    public MetaData metaData;
    public List<T> data;

    public ResponseReader(List<T> items, int total_rows, string id_column_name, string order_by_column_name, string order_by_direction)
    {
        this.total = total_rows;
        this.metaData = new MetaData(typeof(T), id_column_name, order_by_column_name, order_by_direction);
        this.data = items;
    }
}
```

The original emitted JavaScript date constructors. This revision lets Json.NET serialize dates as strings. Match the reader’s date format to the serializer version. The field mapper now recognizes decimal properties and maps bytes to numbers. Nullable values still need explicit handling.
