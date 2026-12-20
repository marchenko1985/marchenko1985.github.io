# Join an object array with commas in C#

I had an `object` whose runtime value was an `object[]`. Convert each item to text before calling the string-array overload. A null entry leaves an empty field.

```csharp
object value = new object[] { 7, null, "blue" };
string text = string.Join(",", Array.ConvertAll<object, string>((object[])value, Convert.ToString));
// 7,,blue
```

The cast won’t turn an `int[]` into an `object[]`. For a typed array on .NET 4 or later, `string.Join(",", numbers)` can use the generic overload directly.
