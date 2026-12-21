# Writing a Terraform provider in C# for a local REST API

I wanted to see how far I could get with an ordinary HTTP API and a few C# classes. Could I write a post in a Terraform file, edit its title, change it behind Terraform's back and have the next plan notice?

I used two small .NET 9 projects. The [posts API](posts.cs) kept posts in a ConcurrentDictionary. The [provider](provider.cs) used TerraformPluginDotNet 0.1.48-alpha. These are the December 2024 sources with the provider address and descriptions changed for the example. The interesting part is how a server-generated ID makes its way back into Terraform.

## What Terraform knows

Save this as `main.tf` in a fresh directory. Use disposable values only. The local toy API reads the username from Basic authentication to assign an author. It never verifies the password.

```hcl
terraform {
  required_providers {
    mactemp = {
      source  = "example.org/terraform/mactemp"
      version = "1.0.0"
    }
  }
}

provider "mactemp" {
  username = "demo"
  password = "dummy"
}

resource "mactemp_post" "example" {
  title = "First draft"
}

output "post_id" {
  value = mactemp_post.example.id
}
```

There are three different identifiers here. The plugin address selects the executable. The resource type `mactemp_post` selects the registered C# handler. The local name `example` gives this instance an address in Terraform state. The API knows none of those names. It uses the integer ID it allocates on POST.

The plugin host registers a configurator, the resource handler and the mapping between the type name and its MessagePack model.

```csharp
services.AddSingleton<Configurator>();
services.AddTerraformProviderConfigurator<Configuration, Configurator>();
services.AddSingleton<IResourceProvider<MactempPostResource>, MactempPostResourceProvider>();
registry.RegisterResource<MactempPostResource>("mactemp_post");
```

The title is required. The ID starts out unknown, so the model uses the library's computed string formatter.

```csharp
[Key("id")]
[Computed]
[Description("Unique ID for this resource.")]
[MessagePackFormatter(typeof(ComputedStringValueFormatter))]
public string? Id { get; set; }
```

PlanAsync returns the proposed object without touching the API. CreateAsync posts just the title and copies the returned ID into that object before returning it. That last assignment is what lets subsequent operations target the same post.

| Handler | HTTP request | What comes back to Terraform |
| --- | --- | --- |
| CreateAsync | POST /v1/posts | Title plus the new ID converted to a string |
| ReadAsync | GET /v1/posts/{id} | The actual title read from the API |
| UpdateAsync | PUT /v1/posts/{id} | The planned object, assuming its ID survived planning |
| DeleteAsync | DELETE /v1/posts/{id} | Completion |

## Installing the local plugin on Apple silicon

With the two linked files in the working directory, recreate the project files using the .NET 9 SDK. The provider also used the Web SDK. Run the API in its own terminal and keep it running throughout the test.

```bash
dotnet new web -n posts -f net9.0
cp posts.cs posts/Program.cs
dotnet run --project posts --no-launch-profile --urls http://localhost:5000
```

In another terminal, publish the provider. The local directory structure matters. Terraform calls Apple silicon `darwin_arm64` while .NET calls it `osx-arm64`. The version in this directory is the provider version from HCL, independent of the NuGet package version.

```bash
dotnet new web -n provider -f net9.0
cp provider.cs provider/Program.cs
dotnet add provider/provider.csproj package TerraformPluginDotNet --version 0.1.48-alpha
dotnet publish provider/provider.csproj -c Release -r osx-arm64 --self-contained true -p:PublishSingleFile=true

dest="$HOME/.terraform.d/plugins/example.org/terraform/mactemp/1.0.0/darwin_arm64"
mkdir -p "$dest"
install -m 755 provider/bin/Release/net9.0/osx-arm64/publish/provider "$dest/terraform-provider-mactemp"
```

The experiment also copied a Serilog configuration beside the binary for diagnostics. Keep logs off the plugin protocol's standard output. With Terraform's default local mirror discovery, run `terraform init` from the directory containing main.tf. Check the address with `terraform providers`. When rebuilding, use a fresh version and update the constraint so a cached binary or checksum doesn't make the result confusing.

## The test I'd repeat

Run `terraform plan`, then `terraform apply`. Inspect `terraform state show mactemp_post.example` and compare the ID with the API. Change the remote title without editing the configuration.

```bash
id=$(terraform output -raw post_id)
url="http://localhost:5000/v1/posts/$id"
curl -fsS -u demo:dummy "$url"
curl -fsS -u demo:dummy -X PUT "$url" -H 'Content-Type: application/json' -d '{"title":"Edited outside Terraform"}'
terraform plan
```

Look for an in-place change back to First draft. If the provider simply returned its previous state from ReadAsync, Terraform would have no way to see the edit. After applying, check that the ID stayed the same, the remote title changed back and another plan is empty. Finish with `terraform destroy` while the API is still running.

The archive contained the implementation, without a saved run transcript. These are checks to run when rebuilding it. There are several ways the prototype can give a misleading result.

* PUT and DELETE ignore the HTTP status. A rejected write can look successful. Check the response and read back the persisted representation before reporting success.
* Restarting the API clears its dictionary. ReadAsync expects a JSON object even on 404. Handle a missing resource explicitly using the provider library's state removal mechanism. Treat authorization and transport errors separately.
* The API allocates the next ID from the current maximum. Concurrent creates can collide and deleted IDs can be reused. Use persistent storage with stable IDs before managing real objects.
* ImportAsync throws NotImplementedException. Starting with an existing post would require an import implementation that reads it by ID and returns the populated resource.
