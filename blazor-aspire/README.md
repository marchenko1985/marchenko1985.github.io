# Trying Blazor and Aspire on a small music catalog

In May 2026 I wanted to see what building an app with Blazor and Aspire felt like. I used Chinook, a sample music database, so I could try two ways of building ordinary list and edit pages against the same PostgreSQL database.

The question I'd ask next time is **what should happen after the first HTML response?** For Artists, following a link to an edit form was fine. For Tracks, I wanted to change a genre filter, page through results and edit a row in a dialog without leaving the list. That one difference changed where the C# ran, which services I needed and where I checked permissions.

This was a demo using .NET 10, Aspire's PostgreSQL integration 13.2.3 and MudBlazor 9.4.0. I never took it into production. The snippets below are excerpts from that setup with unrelated registrations omitted.

## Starting a useful app from an empty database

I wanted to open the catalog and see music on the first run. A healthy PostgreSQL process only told me it could accept connections. I still needed the schema and sample rows.

Aspire let me register the same Operations project twice. Each invocation had its own name, arguments, logs and exit status in the dashboard.

```csharp
var builder = DistributedApplication.CreateBuilder(args);
var postgres = builder.AddPostgres("postgres").WithDataVolume().WithPgWeb();
var chinook = postgres.AddDatabase("chinook");
var mailpit = builder.AddMailPit("mailpit");

var migrator = builder.AddProject<Projects.Operations>("operations-migrator")
    .WithArgs("migrate")
    .WithReference(chinook)
    .WaitFor(chinook);

var seeder = builder.AddProject<Projects.Operations>("operations-seeder")
    .WithArgs("seed")
    .WithReference(chinook)
    .WaitForCompletion(migrator);

builder.AddProject<Projects.Server>("server")
    .WithReference(chinook)
    .WithReference(mailpit)
    .WithEnvironment("Smtp__Host",
        mailpit.GetEndpoint("smtp").Property(EndpointProperty.Host))
    .WithEnvironment("Smtp__Port",
        mailpit.GetEndpoint("smtp").Property(EndpointProperty.Port))
    .WaitForCompletion(seeder)
    .WaitFor(mailpit);

builder.Build().Run();
```

Three calls do different jobs here. `WithReference` supplies connection information. `WaitFor` waits for a long-running dependency to become ready. `WaitForCompletion` lets a one-off job finish successfully before its dependent starts. When the app doesn't start, I can tell whether to look at the database, migration or seed logs.

Mailpit caught the Identity confirmation and password reset emails locally. The Community Toolkit MailPit integration provided the SMTP endpoint. Mapping its host and port to `Smtp__Host` and `Smtp__Port` let the server keep reading its ordinary `Smtp` configuration section even as the host port changed.

I'd test a second startup with the same volume. The seed command runs again, so make it safe to repeat and check that the catalog hasn't doubled.

## Two pages in the same Client project

The folder name was misleading. Both Razor pages lived under Client, but only one needed the browser to run its C#.

| | Artists | Tracks |
| --- | --- | --- |
| Page | Static server rendering | Interactive WebAssembly with prerendering |
| First direct request | Server queries EF Core | Server queries EF Core |
| Next interaction | Navigate or post a form to the server | Browser calls an HTTP API |
| Write protection | Authorize the edit and delete pages | Require authorization on write endpoints |

In this app the Artists page inherited static rendering. It had no `@rendermode` directive. Its edit and delete forms worked with server-side posts. I could have a client registration for the artist service and still never use it on that page.

Tracks had a more interesting failure mode. On a fresh visit the server has to construct the component before the browser has downloaded WebAssembly. Registering a service only in the browser leaves the server unable to inject it. Registering it only on the server can give you convincing initial HTML followed by a broken page.

```razor
@page "/tracks"
@rendermode InteractiveWebAssembly
@inject ITrackService TrackService
@inject IGenreService GenreService
```

The shared project held the interfaces and data models. Here are the two registrations for the same track interface, each in its own process.

```csharp
// Server, including the first render
services.AddScoped<ITrackService, ServerTrackService>();

// Browser, after WebAssembly starts
services.AddHttpClient<ITrackService, ClientTrackService>(
    http => http.BaseAddress = baseAddress)
    .AddHttpMessageHandler<CookieHandler>();
```

The server implementation queried PostgreSQL through EF Core. The browser implementation called the app's API. The API resolved the server implementation again. That kept the database query in one place and avoided a server-to-itself HTTP request during prerendering.

## Why the genre dropdown and the table behaved differently

The component initializes once during prerendering and again in the browser. I wanted the genre list in the first response, but fetching it again immediately made little sense.

```razor
@code {
    [PersistentState]
    public IReadOnlyList<GenreModel>? Genres { get; set; }

    protected override async Task OnInitializedAsync()
    {
        if (Genres is null)
            Genres = await GenreService.GetAllAsync();
    }
}
```

The server put the list into the response and Blazor restored it on the browser instance. The null check matters. An empty list is a valid answer. Initializing the property to an empty collection would skip the first load. Only put data here that the browser is allowed to see.

The track rows followed a different path. MudTable invoked `ServerData="LoadPageAsync"` with its current page and sort settings. It invoked that callback again when the interactive table started. Persisting `Genres` didn't cache the callback result. I accepted that second read.

An earlier version used `InteractiveWebAssemblyRenderMode(prerender: false)`. That simplified service registration at the cost of waiting for WebAssembly before seeing the list. I'd make that trade deliberately. For this page I preferred an immediate first render.

## Check the boundary with a browser and an HTTP client

The demo let anonymous users browse. It used ASP.NET Core Identity cookies for writes. The server serialized authentication state and the browser deserialized it so `AuthorizeView` could show the right buttons. The API enforced the rule with `RequireAuthorization()`. Hiding a button alone would still leave the write endpoint open.

One detail worth copying is how the app handled missing records. Re-executing an API request for a missing album against a GET-only error page could turn a useful 404 into a confusing 405. The server limited that middleware to page requests.

```csharp
app.UseWhen(
    ctx => !ctx.Request.Path.StartsWithSegments("/api"),
    branch => branch.UseStatusCodePagesWithReExecute(
        "/not-found", createScopeForStatusCodePages: true));
```

If I picked this up again, I'd start with four checks.

1. Boot the Aspire host with an empty volume. Check both jobs finish, the server becomes healthy and a known seeded artist appears.
2. Hard-refresh `/tracks`. Inspect the initial HTML and browser network log separately. Expect the genres in the first render and a possible second table read.
3. Change the genre after WebAssembly starts. Confirm the browser calls the API and the list changes. Seeing the first page of tracks only exercises half the design.
4. Check an anonymous write returns 401. Then sign in and delete a missing album in the test database. Expect 404 without an HTML error page.

For a new project I'd build one page of each kind before committing to a render mode for the whole app. The extra client service, endpoint and state transfer earned their place on the interactive list. A simple edit form gave me little reason to repeat that work.
