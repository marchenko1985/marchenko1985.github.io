# Persist a user-scoped setting in a C# desktop application

In the .NET Framework project settings designer, add an integer `Port` with scope `User`. Application-scoped settings are read-only through the generated property. Assigning the new value updates memory. Call `Save()` to persist it for the current Windows user.

```csharp
int currentPort = Properties.Settings.Default.Port;
int newPort = currentPort + 1;

Properties.Settings.Default.Port = newPort;
Properties.Settings.Default.Save();

MessageBox.Show(string.Format("WAS: {0}\nNOW: {1}", currentPort, newPort));
```

The dialog shows the two local values. Restart the application to check persistence. If this is a real TCP port, guard against incrementing past 65535.
