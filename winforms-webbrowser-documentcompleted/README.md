# Ignore frame completions in a WinForms WebBrowser

I wanted to read the last page number from an employers list. `DocumentCompleted` also fired for frames, so the handler sometimes tried to read the pager too early.

```csharp
private void webBrowser1_DocumentCompleted(object sender,
    WebBrowserDocumentCompletedEventArgs e)
{
    var browser = (WebBrowser)sender;
    if (e.Url != browser.Url || browser.ReadyState != WebBrowserReadyState.Complete)
        return;

    // Read the top-level document here.
}
```

The original handler compared only `AbsolutePath`. Two URLs can share a path while pointing to different hosts or queries. Comparing the full URI rules out those matches. A frame with the same URL can still pass, so make repeated calls harmless.

The original page used `$('.b-pager-lite a:last').text()` with jQuery 1.4.2. If a script inserts the pager after load, check for the element separately. Document completion says nothing about later AJAX requests.
