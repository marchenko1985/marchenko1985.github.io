using System.Net.Http.Headers;
using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.Extensions.Options;

var movies = new List<Movie> {
    new("die-hard", "Die Hard", 1988, "user1"),
    new("alien", "Alien", 1979, "user2"),
    new("terminator-2", "Terminator 2: Judgment Day", 1991, "user1"),
    new("rambo", "Rambo", 2008, "user2"),
};

var builder = WebApplication.CreateBuilder(args);

// ADD API KEY AUTH
builder.Services.AddAuthorization().AddAuthentication().AddScheme<ApiKeyAuthenticationOptions, ApiKeyAuthenticationHandler>(ApiKeyAuthenticationOptions.Scheme, options => {});

var app = builder.Build();

// USE API KEY AUTH
app.UseAuthentication();
app.UseAuthorization();

app.MapGet("/", (ClaimsPrincipal user) => new {
    authenticated = user.Identity?.IsAuthenticated,
    scheme = user.Identity?.AuthenticationType,
    user = user.Identity?.Name,
    claims = user.Claims.ToDictionary(c => c.Type, c => c.Value)
});

app.MapGet("/movies", () => movies);

app.MapGet("/movies/{id}", (string id) => movies.FirstOrDefault(m => m.Id == id));

app.MapPost("/movies", (Movie movie) => {
    movies.Add(movie);
    return movie;
}).RequireAuthorization();

app.MapPut("/movies/{id}", (string id, Movie movie) => {
    var index = movies.FindIndex(m => m.Id == id);
    movies[index] = movie;
    return movie;
}).RequireAuthorization();

app.MapDelete("/movies/{id}", (string id) => {
    var index = movies.FindIndex(m => m.Id == id);
    movies.RemoveAt(index);
}).RequireAuthorization();

app.MapPatch("/movies/{id}/likes", (string id) => {
    var index = movies.FindIndex(m => m.Id == id);
    movies[index].Likes++;
    return movies[index];
});

app.Run();

record Movie (string Id, string Title, int Year, string Owner) {
    public int Likes { get; set; } = 0;
}

// API KEY AUTH IMPLEMENTATION DETAILS
class ApiKeyAuthenticationOptions: AuthenticationSchemeOptions {
    public static readonly string Scheme = "ApiKey";
    public string Secret { get; set; } = "SecretApiKey";
}

class ApiKeyAuthenticationHandler(IOptionsMonitor<ApiKeyAuthenticationOptions> options, ILoggerFactory logger, UrlEncoder encoder) : AuthenticationHandler<ApiKeyAuthenticationOptions>(options, logger, encoder) {
    protected override Task<AuthenticateResult> HandleAuthenticateAsync() {
        if (!AuthenticationHeaderValue.TryParse(Request.Headers.Authorization, out var authorization)) {
            return Task.FromResult(AuthenticateResult.Fail("Missing Authorization header"));
        }

        if (authorization.Scheme != ApiKeyAuthenticationOptions.Scheme) {
            return Task.FromResult(AuthenticateResult.Fail("Invalid Authorization Scheme"));
        }

        if (authorization.Parameter != options.CurrentValue.Secret) {
            return Task.FromResult(AuthenticateResult.Fail("Invalid ApiKey"));
        }

        var claims = new[] { 
          new Claim(ClaimTypes.Name, "service2service") // the same way as with JWT, we are going to add "unique_name" claim which will be recognized and used by dotnet whenever we want current username
        };
        var identity = new ClaimsIdentity(claims, ApiKeyAuthenticationOptions.Scheme);
        var principal = new ClaimsPrincipal(identity);
        var ticket = new AuthenticationTicket(principal, ApiKeyAuthenticationOptions.Scheme);

        return Task.FromResult(AuthenticateResult.Success(ticket));
    }
}
