# Get an enum member name as a string in C#

Use `nameof(AppStateKeys.INDEX_COUNTER)` for a known member. For runtime values use `Enum.GetName`, which returns null for an unnamed value.

```csharp
public enum AppStateKeys {
  INDEX_COUNTER
}

// ...

string keyString = Enum.GetName(typeof(AppStateKeys), AppStateKeys.INDEX_COUNTER);
```

Both yield `INDEX_COUNTER`. Renaming the member changes the application state key.
