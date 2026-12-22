# Query Azure SQL from an AKS pod without a database password

My first diagnostic listed Azure subscriptions from a temporary pod. It returned an empty list. Could the application still connect to Azure SQL? Yes. The subscription request asks Azure Resource Manager what the identity can see. Azure SQL checks a token for a different audience and looks up a principal in the target database.

The September 2023 sample used .NET 7 and `Microsoft.Data.SqlClient` 5.1.1. The interesting part was how little the console app knew about Kubernetes.

## Test with the application's service account

Use the [AKS workload identity setup](../../../2024/03/passwordless-journey/README.md) for the issuer, service account annotation and federated credential. Skip the Blob Storage role. The subject must match `system:serviceaccount:demo:orders-api` for this example.

With Microsoft Entra authentication configured on the SQL server, connect as the Entra administrator to the **orders database**. Give the managed identity a database user. Here `orders-reader` is the identity's unique display name.

```sql
CREATE USER [orders-reader] FROM EXTERNAL PROVIDER;
GRANT SELECT ON OBJECT::dbo.Orders TO [orders-reader];
```

I used a disposable SDK pod to separate identity problems from application startup. This reconstruction assumes the namespace and service account already exist.

```sh
kubectl run sql-check -n demo --rm -it --restart=Never \
  --image=mcr.microsoft.com/dotnet/sdk:8.0 \
  --labels=azure.workload.identity/use=true \
  --overrides='{"spec":{"serviceAccountName":"orders-api"}}' \
  --command -- bash
```

Inside the pod, check the injected configuration without printing the token.

```sh
test -n "$AZURE_CLIENT_ID" && test -n "$AZURE_TENANT_ID" &&
  test -r "$AZURE_FEDERATED_TOKEN_FILE" && echo "Identity inputs present"

dotnet new console -o /tmp/probe
cd /tmp/probe
dotnet add package Microsoft.Data.SqlClient --version '6.1.*'
```

Replace `Program.cs` with this version, substitute your server and database, then run `dotnet run`. The original query selected a literal greeting. Returning the database and user makes an unexpected credential visible.

```csharp
using Microsoft.Data.SqlClient;

using var connection = new SqlConnection(
    "Server=tcp:example.database.windows.net,1433;Database=orders;" +
    "Authentication=Active Directory Default;Encrypt=True;");
await connection.OpenAsync();

using var command = connection.CreateCommand();
command.CommandText = "SELECT CONCAT(DB_NAME(), ' / ', USER_NAME())";
Console.WriteLine(await command.ExecuteScalarAsync());
command.CommandText = "SELECT TOP (1) 1 FROM dbo.Orders";
await command.ExecuteScalarAsync();
Console.WriteLine("SELECT allowed");
```

The first query checks who connected. The second checks the grant even when the table is empty. On a laptop the default credential chain can use an Azure CLI login. Seeing my own user there tells me nothing about the pod's permissions.

If the pod times out, check DNS, the SQL firewall and the network path. If token acquisition fails, compare the issuer, namespace, service account and client ID. For a token-identified principal login failure, check the tenant and the user in the named database. Granting subscription Reader just to make the original diagnostic return a row would answer the wrong question.

The example uses the 6.1 driver line. With [SqlClient 7 and later](https://learn.microsoft.com/en-us/sql/connect/ado-net/sql/azure-active-directory-authentication), also install `Microsoft.Data.SqlClient.Extensions.Azure` for Entra authentication.
