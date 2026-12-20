# Merging request values with defaults in a NameValueCollection

A missing or empty request value should keep the default. A nonempty value should replace it. `Union` already returns distinct keys, so grouping the keys a second time adds nothing.

```csharp
NameValueCollection def = new NameValueCollection();

def.Add("p1", "v1");
def.Add("p2", "v2");
def.Add("p3", "v3");

NameValueCollection req = new NameValueCollection();
req.Add("p2", "new-v2");
req.Add("p1", string.Empty);

foreach (var key in def.AllKeys.Union(req.AllKeys, StringComparer.OrdinalIgnoreCase))
{
    var value = string.IsNullOrEmpty(req[key]) ? def[key] : req[key];
    Console.WriteLine("{0} = {1}", key, value);
}
```

The result is `p1 = v1`, `p2 = new-v2` and `p3 = v3`. The empty string for `p1` is treated as absent. If an empty string means “clear this field”, use `req[key] ?? def[key]` instead. This example assumes a single value per key.
