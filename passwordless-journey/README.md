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

## Debug a short-lived job

Run a diagnostic pod with the same namespace, image, service account and workload label but a harmless command. Check the projected file exists without printing it. Missing injection points to the pod template. A failed exchange suggests the issuer, audience or subject. If the exchange succeeds but listing fails, check the resource URL, firewall, storage role assignment and propagation delay.

[AKS workload identity](https://learn.microsoft.com/en-us/azure/aks/workload-identity-overview) · [Projected service account tokens](../../../2023/08/kubernetes-oidc-between-services/README.md)
