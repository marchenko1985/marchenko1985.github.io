using System.ComponentModel;
using System.Net.Http.Headers;
using System.Text;
using MessagePack;
using TerraformPluginDotNet;
using TerraformPluginDotNet.ProviderConfig;
using TerraformPluginDotNet.ResourceProvider;
using TerraformPluginDotNet.Resources;
using TerraformPluginDotNet.Serialization;

public class MactempPostResourceProvider(Configurator configurator) : IResourceProvider<MactempPostResource>
{
  public Task<MactempPostResource> PlanAsync(MactempPostResource? prior, MactempPostResource proposed)
  {
    return Task.FromResult(proposed);
  }

  public async Task<MactempPostResource> CreateAsync(MactempPostResource resource)
  {
    var http = new HttpClient();
    http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Basic", Convert.ToBase64String(Encoding.ASCII.GetBytes($"{configurator.Config!.Username}:{configurator.Config!.Password}")));
    var res = await http.PostAsJsonAsync("http://localhost:5000/v1/posts", new { title = resource.Title });
    var dict = await res.Content.ReadFromJsonAsync<Dictionary<string, object>>();

    resource.Id = dict!["id"].ToString();
    return resource;
  }

  public async Task DeleteAsync(MactempPostResource resource)
  {
    var http = new HttpClient();
    http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Basic", Convert.ToBase64String(Encoding.ASCII.GetBytes($"{configurator.Config!.Username}:{configurator.Config!.Password}")));
    await http.DeleteAsync("http://localhost:5000/v1/posts/" + resource.Id);
  }

  public async Task<MactempPostResource> ReadAsync(MactempPostResource resource)
  {
    var http = new HttpClient();
    http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Basic", Convert.ToBase64String(Encoding.ASCII.GetBytes($"{configurator.Config!.Username}:{configurator.Config!.Password}")));
    var res = await http.GetAsync("http://localhost:5000/v1/posts/" + resource.Id);
    var dict = await res.Content.ReadFromJsonAsync<Dictionary<string, object>>();

    resource.Title = dict!["title"].ToString()!;

    return resource;
  }

  public async Task<MactempPostResource> UpdateAsync(MactempPostResource? prior, MactempPostResource planned)
  {
    var http = new HttpClient();
    http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Basic", Convert.ToBase64String(Encoding.ASCII.GetBytes($"{configurator.Config!.Username}:{configurator.Config!.Password}")));
    await http.PutAsJsonAsync("http://localhost:5000/v1/posts/" + planned.Id, new { title = planned.Title });
    return planned;
  }

  public async Task<IList<MactempPostResource>> ImportAsync(string id)
  {
    throw new NotImplementedException();
  }
}

public static class Program
{
  public static Task Main(string[] args)
  {
    return TerraformPluginHost.RunAsync(args, "example.org/terraform/mactemp", (services, registry) =>
    {
      services.AddSingleton<Configurator>();
      services.AddTerraformProviderConfigurator<Configuration, Configurator>();
      services.AddSingleton<IResourceProvider<MactempPostResource>, MactempPostResourceProvider>();
      registry.RegisterResource<MactempPostResource>("mactemp_post");
    });
  }
}

[SchemaVersion(1)]
[MessagePackObject]
public class MactempPostResource
{
  [Key("id")]
  [Computed]
  [Description("Unique ID for this resource.")]
  [MessagePackFormatter(typeof(ComputedStringValueFormatter))]
  public string? Id { get; set; }

  [Key("title")]
  [Description("Post title.")]
  [Required]
  public string Title { get; set; } = default!;
}

[MessagePackObject]
public class Configuration
{
  [Key("username")]
  [Required]
  [Description("Email for demo.")]
  public string Username { get; set; } = default!;

  [Key("password")]
  [Required]
  [Description("password for demo.")]
  public string Password { get; set; } = default!;
}

public class Configurator : IProviderConfigurator<Configuration>
{
  public Configuration? Config { get; private set; }

  public Task ConfigureAsync(Configuration config)
  {
    Config = config;
    return Task.CompletedTask;
  }
}
