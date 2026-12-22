# Follow an AKS workload identity from a pod to Azure Blob Storage

I started with a storage account connection string and wanted the same .NET code to work from my laptop and an AKS job without distributing a storage account key. The “S3” in my original sketch was Azure Blob Storage. The test was to list blobs in a container named `demo`.

```csharp
using Azure.Identity;
using Azure.Storage.Blobs;

var client = new BlobServiceClient(
    new Uri("https://example.blob.core.windows.net"),
    new DefaultAzureCredential());
await foreach (var blob in client.GetBlobContainerClient("demo").GetBlobsAsync())
    Console.WriteLine(blob.Name);
```

Install Azure.Identity and Azure.Storage.Blobs. Replace the account name. Locally the credential chain can use an Azure CLI login. In AKS I wanted the pod identity to be unambiguous. Check which credential the chain actually selects, or use `WorkloadIdentityCredential` explicitly in the deployed job.

## Bind the identities

1. Enable the AKS OIDC issuer and workload identity integration. Create a user-assigned managed identity and grant its principal **Storage Blob Data Reader** scoped to the test container. Subscription visibility does not imply permission to read blobs.
2. Define a federated identity credential with the exact AKS issuer, subject `system:serviceaccount:dev:reader` and audience `api://AzureADTokenExchange`. A different namespace changes the subject.
3. Annotate the ServiceAccount and opt the pod into mutation. A Job needs the label on its pod template.

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: reader
  namespace: dev
  annotations:
    azure.workload.identity/client-id: "<managed-identity-client-id>"
---
apiVersion: batch/v1
kind: Job
metadata:
  name: list-blobs
  namespace: dev
spec:
  template:
    metadata:
      labels:
        azure.workload.identity/use: "true"
    spec:
      serviceAccountName: reader
      restartPolicy: Never
      containers:
        - name: reader
          image: registry.example.org/list-blobs:1
```

## Why two tokens appear

The webhook projects a Kubernetes token and sets `AZURE_FEDERATED_TOKEN_FILE`, `AZURE_CLIENT_ID` and `AZURE_TENANT_ID`. The SDK presents that signed assertion to Microsoft Entra. Entra checks the issuer’s published keys and federation rules, then issues an access token for Storage. Storage applies its own data-plane permissions. The Kubernetes assertion itself has the exchange audience, so sending it directly to Storage fails.

My manual REST check used an account-specific scope and `x-ms-version: 2021-08-06`. The standard Storage resource scope is `https://storage.azure.com/.default`. Check the token audience supported by the target. The resource audience and the role assignment scope solve different problems.

## Calling another application

The tenant ID identifies the directory. An app registration defines the application and its client ID. The enterprise application is its local service principal. Use the principal’s **object ID** when assigning permissions. An application registration can also trust a federated credential.

The next test exposed a `Hello` delegated scope on `myapi` and used a separate console client. For an unattended application define an application role instead and assign it to the calling principal. Request `api://<api-client-id>/.default`, validate the resulting audience and issuer at the API, then enforce the role. A delegated permission applies to a signed-in user.

### Three IDs for one assignment

The March 2023 folder was called `apikeys`, but the console client acquired an Entra access token. One API used `AddJwtBearer` directly and the other used `AddMicrosoftIdentityWebApi`. The useful part to reconstruct was how an unattended client gets permission to call our own API.

Suppose the API exposes an app role with value `Files.Read.All` and allowed member type `Application`. This is a role on our example API. It grants no access to Microsoft Graph files. In the same tenant, look up both enterprise applications and the role **on the target API**.

| Field | Value to use |
|---|---|
| `principalId` | Object ID of the caller's service principal. For a managed identity this is its principal ID. |
| `resourceId` | Object ID of the API's service principal in this tenant. |
| `appRoleId` | GUID of the specific app role defined by the API. |

The archived script used the [Microsoft Graph app role assignment endpoint](https://learn.microsoft.com/en-us/graph/api/serviceprincipal-post-approleassignments?view=graph-rest-1.0). An administrator can provision the assignment once with an appropriately authorized Graph client. Check existing assignments before repeating it. The runtime workload only needs permission to call the target API.

```http
POST https://graph.microsoft.com/v1.0/servicePrincipals/{caller-principal-id}/appRoleAssignments
Content-Type: application/json

{
  "principalId": "{caller-principal-id}",
  "resourceId": "{api-principal-id}",
  "appRoleId": "{role-definition-id}"
}
```

The API's **client ID** appears in a different place. With the default App ID URI, the caller uses it to request the token. Here is a reconstruction using the same `Azure.Identity` credential chain as the storage example. The original probe printed the token. This version sends it directly to the API.

```csharp
using Azure.Core;
using Azure.Identity;
using System.Net.Http.Headers;

var apiId = Environment.GetEnvironmentVariable("API_CLIENT_ID")
    ?? throw new InvalidOperationException("Missing API_CLIENT_ID");
var credential = new DefaultAzureCredential();
var request = new TokenRequestContext(new[] { $"api://{apiId}/.default" });
var token = await credential.GetTokenAsync(request, CancellationToken.None);

using var client = new HttpClient();
client.DefaultRequestHeaders.Authorization =
    new AuthenticationHeaderValue("Bearer", token.Token);
using var response = await client.GetAsync("https://api.example.org/files");
Console.WriteLine((int)response.StatusCode);
```

### Prove the API enforces the role

Both original claim viewers ran authentication middleware but lacked an endpoint authorization requirement. An anonymous request could reach a handler and return an empty claim list. A 200 from that probe proved very little.

For a single-tenant API configured to receive **v2 access tokens**, the expected audience is the API client ID GUID. The original experiment also used a v1-style App ID URI audience. Match the validator to the token version configured by the resource API. The `/.default` suffix belongs only in the token request.

This minimal API uses `Microsoft.AspNetCore.Authentication.JwtBearer`. Configure `TenantId` and `ApiClientId` from trusted settings. The role check uses the role's **value**, not the GUID used to assign it.

```csharp
using Microsoft.AspNetCore.Authentication.JwtBearer;

var builder = WebApplication.CreateBuilder(args);
var tenant = Guid.Parse(builder.Configuration["TenantId"]!);
var api = Guid.Parse(builder.Configuration["ApiClientId"]!);

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.Authority = $"https://login.microsoftonline.com/{tenant}/v2.0";
        options.Audience = api.ToString();
        options.MapInboundClaims = false;
    });
builder.Services.AddAuthorization(options =>
    options.AddPolicy("ReadFiles", policy => policy
        .RequireAuthenticatedUser()
        .RequireClaim("roles", "Files.Read.All")
        .RequireAssertion(ctx => !ctx.User.HasClaim(c => c.Type == "scp"))));

var app = builder.Build();
app.UseAuthentication();
app.UseAuthorization();
app.MapGet("/files", () => Results.Ok(new[] { "demo.txt" }))
    .RequireAuthorization("ReadFiles");
app.Run();
```

Test the same URL with no token, a token for Storage, a valid API token missing the role and the assigned workload's token. Expect 401, 401, 403 and 200 respectively. If Entra requires assignment, the unassigned caller may fail to acquire a token in the first place. After changing permissions, allow for propagation and acquire a fresh token.

A laptop login can give `DefaultAzureCredential` a delegated identity. A token carrying `scp` deliberately fails this policy. For a workload-only deployment I would select the intended credential explicitly. If only one caller should be allowed, also restrict its validated identity. Other applications could receive the same role.

I compiled both reconstructions on .NET 10 and exercised the policy locally with synthetic identities. It rejected anonymous, missing-role and delegated identities and accepted the workload with the role. This tests the policy after authentication. The token exchange and HTTP status codes above still need a configured tenant to verify end to end.

## Debug a short-lived job

Run a diagnostic pod with the same namespace, image, service account and workload label but a harmless command. Check the projected file exists without printing it. Missing injection points to the pod template. A failed exchange suggests the issuer, audience or subject. If the exchange succeeds but listing fails, check the resource URL, firewall, storage role assignment and propagation delay.

[AKS workload identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview) · [Projected service account tokens](../../../2023/08/kubernetes-oidc-between-services/README.md)
