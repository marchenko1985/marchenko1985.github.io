# Enum Get Key String Name

```csharp
public enum AppStateKeys {
  INDEX_COUNTER
}

// ...

string keyString = Enum.GetName(typeof(AppStateKeys), AppStateKeys.INDEX\_COUNTER);
```
