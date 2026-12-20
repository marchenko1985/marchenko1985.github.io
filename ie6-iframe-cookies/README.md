# Why a login inside an iframe lost its session in IE6

The login form worked on its own site. Embedding it in a different site's iframe made the session cookie a third-party cookie, which IE6 could reject under its privacy settings.

The historical ASP.NET workaround added a P3P compact policy header to the response that set the cookie.

```csharp
Page.Response.AddHeader("P3P", "CP=\"CAO PSA OUR\"");
```

Those tokens describe a site's data practices. Copying them blindly can misrepresent the site. P3P is obsolete. For a current cross-site login, prefer top-level navigation and check the browser's cookie policy. Even `SameSite=None; Secure` cannot override a browser's third-party cookie block.

A Facebook iframe application on IE7 and IE8 also showed this error:

```text
HTML Parsing Error: Unable to modify the parent container element before the child element is closed (KB927917)
```

I suspected a script served through `ScriptResource.axd`. The error concerns DOM changes during parsing, and the original observation did not establish that cookies caused it.
