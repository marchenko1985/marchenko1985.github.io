using System.IdentityModel.Tokens.Jwt;
using System.Net.Http.Headers;
using System.Security.Claims;
using System.Text;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;

var builder = WebApplication.CreateBuilder(args);

// ADD MULTIPLE JWT
builder.Services.AddAuthentication("Unknown")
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
// API KEY
.AddScheme<ApiKeyAuthenticationOptions, ApiKeyAuthenticationHandler>("ApiKey", options => {})
// WIREUP BOTH AUTHENTICATIONS
.AddPolicyScheme("Unknown", "Dynamically depetermine which auth to use", options => {
  options.ForwardDefault = "ApiKey"; // fallback
  options.ForwardDefaultSelector = context => {
    if (!AuthenticationHeaderValue.TryParse(context.Request.Headers.Authorization, out var authorization)) {
      return null;
    }

    if (authorization.Scheme == "ApiKey") {
      return "ApiKey";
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

// AUTHORIZATION POLICIES
builder.Services.AddAuthorizationBuilder()
    .AddPolicy("AuthenticatedWithAnyScheme", policy => policy.AddAuthenticationSchemes("FirstJwt", "SecondJwt", "ApiKey").RequireAuthenticatedUser())
    .AddPolicy("AuthenticatedWithJwt", policy => policy.AddAuthenticationSchemes("FirstJwt", "SecondJwt").RequireAuthenticatedUser())
    .AddPolicy("AuthenticatedWithApiKey", policy => policy.AddAuthenticationSchemes("ApiKey").RequireAuthenticatedUser());

var app = builder.Build();

// USE BOTH JWT AND API KEY AUTH
app.UseAuthentication();
app.UseAuthorization();

var demo = (ClaimsPrincipal user) => new {
    authenticated = user.Identity?.IsAuthenticated,
    scheme = user.Identity?.AuthenticationType,
    user = user.Identity?.Name,
    claims = user.Claims.ToDictionary(c => c.Type, c => c.Value)
};

app.MapGet("/", demo);
app.MapGet("/any", demo).RequireAuthorization("AuthenticatedWithAnyScheme");
app.MapGet("/jwt", demo).RequireAuthorization("AuthenticatedWithJwt");
app.MapGet("/apikey", demo).RequireAuthorization("AuthenticatedWithApiKey");

app.Run();

// API KEY IMPLEMENTATION DETAILS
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
          new Claim(ClaimTypes.Name, "service2service")
        };
        var identity = new ClaimsIdentity(claims, ApiKeyAuthenticationOptions.Scheme);
        var principal = new ClaimsPrincipal(identity);
        var ticket = new AuthenticationTicket(principal, ApiKeyAuthenticationOptions.Scheme);

        return Task.FromResult(AuthenticateResult.Success(ticket));
    }
}
