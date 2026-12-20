# C# string join array of objects

```csharp
string.Join(",", Array.ConvertAll<object, string>((object[])value, Convert.ToString))
```
