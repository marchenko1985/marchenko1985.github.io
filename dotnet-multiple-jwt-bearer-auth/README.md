# Choose between two JWT issuers and API keys in ASP.NET Core

The movie service started with anonymous reads and authenticated writes. I then needed to distinguish users from two issuers and a service calling with an API key. The central question was which handler should authenticate each request and which endpoints should trust that identity.

## Route to a handler

The [two-issuer prototype](multiplejwt/Program.cs) registers `FirstJwt` and `SecondJwt`, then an `AddPolicyScheme` selector. It reads the incoming bearer token’s issuer **only to route** to a configured handler. Each handler must independently verify its own signature, issuer, audience and expiry. Reject unknown issuers. Never discover a trust endpoint from the request itself.

In this version of .NET the handler mapped `sub` to NameIdentifier and `unique_name` to Name. To use literal claim names, disable inbound mapping and configure `NameClaimType` deliberately. Identify a user by issuer and subject together. Different issuers can use the same subject.

The [API key example](apikeyauth/Program.cs) creates a service principal for the `ApiKey` scheme. The original examples contain fixed demonstration values. For actual service access use managed credentials, scoped privileges and a rotation plan. A missing credential for an unrelated scheme should return `NoResult`.

## Test each endpoint separately

The [policy demo](policies/Program.cs) names the allowed authentication schemes explicitly. The expected matrix for an otherwise valid credential is shown below.

| Path | First JWT | Second JWT | API key | Anonymous |
| --- | --- | --- | --- | --- |
| `/any` | Allow | Allow | Allow | Challenge |
| `/jwt` | Allow | Allow | Challenge | Challenge |
| `/apikey` | Challenge | Challenge | Allow | Challenge |

These tests establish identity only. Add an authorization requirement for operations such as deleting another user’s movie. Remove the diagnostic endpoint that returns all claims before deployment. The sample’s `ToDictionary` can also fail when a claim type repeats.

[Original dependencies](dependencies.txt)
