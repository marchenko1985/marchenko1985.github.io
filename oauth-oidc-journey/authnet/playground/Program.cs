using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Mime;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Web;

using Microsoft.AspNetCore.Mvc;
using Microsoft.IdentityModel.Protocols.OpenIdConnect;
using Microsoft.IdentityModel.Tokens;

/*
dotnet add package Microsoft.IdentityModel.Protocols.OpenIdConnect

Microsoft.IdentityModel.Protocols.OpenIdConnect enums like OpenIdConnectGrantTypes.RefreshToken https://learn.microsoft.com/en-us/dotnet/api/microsoft.identitymodel.protocols.openidconnect?view=msal-web-dotnet-latest
System.IdentityModel.Tokens.Jwt enums like JwtConstants.TokenType
*/

var rsa = RSA.Create();
rsa.ImportFromPem(File.ReadAllText("../../private.pem")); // "openssl genrsa -out private.pem 2048" and optionally "openssl rsa -in private.pem -pubout -out public.pem"

var jwk = JsonWebKeyConverter.ConvertFromRSASecurityKey(new RsaSecurityKey(rsa));
jwk.Kid = "mykey";
jwk.Alg = SecurityAlgorithms.RsaSha256;
jwk.Use = JsonWebKeyUseNames.Sig;

// var jwks = new JsonWebKeySet();
// jwks.Keys.Add(jwk);


var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

app.MapGet("/", () => "Hello World!");

app.MapGet("/.well-known/openid-configuration", (HttpRequest req) => new
{
    // https://openid.net/specs/openid-connect-discovery-1_0.html#ProviderMetadata
    issuer = $"{req.Scheme}://{req.Host}",
    authorization_endpoint = $"{req.Scheme}://{req.Host}/authorization",
    token_endpoint = $"{req.Scheme}://{req.Host}/token",
    jwks_uri = $"{req.Scheme}://{req.Host}/jwks",
    response_types_supported = new[] { OpenIdConnectResponseType.Code, OpenIdConnectResponseType.Token },
    subject_types_supported = new[] { "public" },
    id_token_signing_alg_values_supported = new[] { SecurityAlgorithms.RsaSha256 },
    code_challenge_methods_supported = new[] { "plain", "S256" }
});

// app.MapGet("/jwks", () => jwks); // TODO: returns way to many data, including nullish values
app.MapGet("/jwks", () => new
{
    keys = new[]
    {
        new
        {
            kid = jwk.Kid,
            kty = jwk.Kty,
            alg = jwk.Alg,
            use = jwk.Use,
            n = jwk.N,
            e = jwk.E
        }
    }
});

/*
http://localhost:5000/authorization?response_type=code&client_id=client1&redirect_uri=http://localhost
*/
app.MapGet("/authorization", (HttpRequest request, HttpResponse response) =>
{
    response.ContentType = MediaTypeNames.Text.Html;

    // just for demo
    if (!request.Query.TryGetValue("response_type", out var responseType))
    {
        return response.WriteAsync("<h1>response type is required</h1>");
    }

    if (responseType != "code" && responseType != "token")
    {
        return response.WriteAsync("<h1>unknown response type</h1>");
    }
    
    return response.WriteAsync("""
                               <fieldset>
                               <legend>login</legend>
                               <form method="POST">
                               <table>
                               <tr><td><label for="username">username</label></td><td><input type="text" id="username" name="username" required /></td></tr>
                               <tr><td><label for="password">password</label></td><td><input type="password" name="password" id="password" required /></td></tr>
                               <tr><td></td><td><input type="hidden" name="csrf" value="TODO: do not forget about CSRF" /><input type="submit" value="submit" /></td></tr>
                               </table>
                               </form>
                               </fieldset>
                               """);
});

app.MapPost("/authorization", ([FromQuery(Name = "redirect_uri")]string redirectUri, HttpResponse response) =>
{
    var uri = new UriBuilder(redirectUri);
    var query = HttpUtility.ParseQueryString(uri.Query);
    query.Set("code", "123");
    uri.Query = query.ToString();
    
    response.Redirect(uri.ToString());
});

/*
curl -X POST localhost:5000/token
*/
app.MapPost("/token", (HttpRequest req) =>
{
    var oneHour = 3600;
    var now = DateTime.Now;
    var issuer = $"{req.Scheme}://{req.Host}";
    var audience = "comments";
    var claims = new[] { new Claim(JwtRegisteredClaimNames.Sub, "user1") };
    var notBefore = now.AddSeconds(-10);
    var expires = now.AddSeconds(oneHour);
    var signingCredentials = new SigningCredentials(new RsaSecurityKey(rsa), SecurityAlgorithms.RsaSha256);
    var jwt = new JwtSecurityToken(issuer, audience, claims, notBefore, expires, signingCredentials);
    return new { access_token = new JwtSecurityTokenHandler().WriteToken(jwt), token_type = "Bearer", expires_in = oneHour };
});

app.Run();