using System.IdentityModel.Tokens.Jwt;
using System.Net.Http.Headers;
using System.Security.Claims;
using System.Text;
using Microsoft.IdentityModel.Tokens;

var movies = new List<Movie> {
    new("die-hard", "Die Hard", 1988, "user1"),
    new("alien", "Alien", 1979, "user2"),
    new("terminator-2", "Terminator 2: Judgment Day", 1991, "user1"),
    new("rambo", "Rambo", 2008, "user2"),
};

var builder = WebApplication.CreateBuilder(args);

// ADD MULTIPLE JWT
builder.Services.AddAuthorization().AddAuthentication("Unknown")
// FIRST JWT
.AddJwtBearer("FirstJwt", options => {
    options.TokenValidationParameters = new TokenValidationParameters {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidateIssuerSigningKey = true,
        ValidIssuer = "https://contoso.com",
        ValidAudience = "http://localhost:5000",
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes("SECRET_USED_TO_SIGN_OUR_CUSTOM_JWT_TOKENS"))
    };
})
// SECOND JWT
.AddJwtBearer("SecondJwt", options => {
    options.TokenValidationParameters = new TokenValidationParameters {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidateIssuerSigningKey = true,
        ValidIssuer = "https://example.com",
        ValidAudience = "http://localhost:5000",
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes("SECOND_SECRET_FOR_JWT_TOKEN_SIGN"))
    };
})
// WIREUP BOTH AUTHENTICATIONS
.AddPolicyScheme("Unknown", "Dynamically depetermine which JWT to use", options => {
  options.ForwardDefault = "FirstJwt"; // fallback
  options.ForwardDefaultSelector = context => {
    if (!AuthenticationHeaderValue.TryParse(context.Request.Headers.Authorization, out var authorization)) {
      return null;
    }

    if (authorization.Scheme != "Bearer") {
      return null;
    }

    var handler = new JwtSecurityTokenHandler();

    if (!handler.CanReadToken(authorization.Parameter)) {
      return null;
    }

    var issuer = handler.ReadJwtToken(authorization.Parameter).Issuer;

    if (issuer == "https://contoso.com") {
      return "FirstJwt";
    }

    if (issuer == "https://example.com") {
      return "SecondJwt";
    }

    return null;
  };
});

var app = builder.Build();

// USE BOTH JWT AND API KEY AUTH
// not how it always stays the same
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
}).RequireAuthorization(); // <- REQUIRES AUTH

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
