using System.Net.Mime;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Web;

using Microsoft.AspNetCore.Mvc;

var rsa = RSA.Create();
rsa.ImportFromPem(File.ReadAllText("../../private.pem")); // "openssl genrsa -out private.pem 2048" and optionally "openssl rsa -in private.pem -pubout -out public.pem"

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
    response_types_supported = new[] { "code", "token" },
    subject_types_supported = new[] { "public" },
    id_token_signing_alg_values_supported = new[] { "RS256" },
    code_challenge_methods_supported = new[] { "plain", "S256" }
});

app.MapGet("/jwks", () => new
{
    keys = new[]
    {
        new
        {
            kid = "jwk1",
            kty = "RSA",
            alg = "RS256",
            use = "sig",
            n = Convert.ToBase64String(rsa.ExportParameters(false).Modulus!).TrimEnd('=').Replace('+', '-').Replace('/', '_'),
            e = Convert.ToBase64String(rsa.ExportParameters(false).Exponent!).TrimEnd('=').Replace('+', '-').Replace('/', '_')
        }
    }
});

/*
http://localhost:5000/authorization?response_type=code&client_id=client1&redirect_uri=http://localhost
*/
app.MapGet("/authorization", ([FromQuery(Name = "response_type")]string responseType, HttpResponse response) =>
{
    response.ContentType = MediaTypeNames.Text.Html;

    // just for demo
    if (!string.Equals("code", responseType) && !string.Equals("token", responseType))
    {
        return response.WriteAsync("<h1>response type is missing or malformed</h1>");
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
    var expiration = 3600;
    var header = Convert.ToBase64String(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
    {
        typ = "JWT",
        alg = "RS256", 
        kid = "key1"
    }))).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    
    var payload = Convert.ToBase64String(Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new
    {
        sub = "user1",
        nbf = DateTimeOffset.Now.AddSeconds(-10).ToUnixTimeSeconds(),
        iat = DateTimeOffset.Now.ToUnixTimeSeconds(),
        exp = DateTimeOffset.Now.AddSeconds(expiration).ToUnixTimeSeconds(),
        iss = $"{req.Scheme}://{req.Host}",
        aud = "comments"
    }))).TrimEnd('=').Replace('+', '-').Replace('/', '_');

    var signature = Convert.ToBase64String(rsa.SignData(Encoding.UTF8.GetBytes($"{header}.{payload}"), HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1)).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    
    return new { access_token = $"{header}.{payload}.{signature}", token_type = "Bearer", expires_in = expiration };
});

app.Run();