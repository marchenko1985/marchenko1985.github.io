# Simulate an authenticated user in an ASP.NET Core 2.x demo

For a local demo I wanted to exercise `[Authorize]` without setting up an identity store. The handler trusted the `user` query parameter, so anyone could impersonate any name. Keep this scheme confined to isolated tests.

Inside `HandleAuthenticateAsync` the important detail was the authentication type passed to `ClaimsIdentity`. Without a nonempty type, `IsAuthenticated` is false even with a name claim.

```csharp
var name = Request.Query["user"].ToString();
if (string.IsNullOrWhiteSpace(name))
    return Task.FromResult(AuthenticateResult.NoResult());

var claims = new[] { new Claim(ClaimTypes.Name, name) };
var identity = new ClaimsIdentity(claims, Scheme.Name);
var ticket = new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name);
return Task.FromResult(AuthenticateResult.Success(ticket));
```

I registered the handler with `AddScheme`, set it as the default authenticate and challenge scheme, and called `UseAuthentication` before `UseMvc`. The controller returned `User.Identity.Name` on the open route and a fixed string on the protected route.

| Route | Anonymous | With `?user=mac` |
| --- | --- | --- |
| `/whoami` | 204, null name | 200, mac |
| `/secret` | 401 challenge | 200, Secret |

The original comment put the challenge on the wrong URL. An authentication handler returning `NoResult` does not by itself protect an open action.
