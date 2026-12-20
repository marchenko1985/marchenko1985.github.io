# Read Catch.com notes from the old Snaptic API in C#

The service was branded Catch, but my client still fetched `/v1/notes.json` from `api.snaptic.com`. That naming mismatch is the useful clue when looking through an old project.

```csharp
// Historical WinForms fragment. Authentication omitted.
using (var client = new WebClient())
{
    string json = client.DownloadString("https://api.snaptic.com/v1/notes.json");
    MessageBox.Show(json);
}
```

Catch shut down in 2013. The original used an Authorization header and displayed the raw response. Don’t send credentials to that old endpoint.

[Archived client documentation](https://github.com/catch/docs-api) · [REST quick start](https://github.com/catch/docs-api/wiki/Catch-REST-API-Quickstart-Guide)
