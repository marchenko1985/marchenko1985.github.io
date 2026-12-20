using System.Net.Http.Headers;
using k8s;
using Refit;

var builder = WebApplication.CreateBuilder(args);

// depending on where our app is running we need either cluster or local token provider
builder.Services.AddSingleton<IKubernetesTokenProvider>(_ => KubernetesClientConfiguration.IsInCluster() ? new ClusterTokenProvider("/var/run/secrets/tokens/oidc-token") : new LocalTokenProvider("production", "mactemp", new [] { "hello" }, "/Users/mac/Documents/dotfiles/kube/prod.yml" /* do not pass me to use default kube config */));
builder.Services.AddSingleton<BearerTokenHandler>();

// register our client with handler
builder.Services
  .AddHttpClient("demo", c => c.BaseAddress = new Uri("http://localhost:8000"))
  .AddTypedClient(RestService.For<IDemoClient>)
  .AddHttpMessageHandler<BearerTokenHandler>();

var app = builder.Build();

app.MapGet("/", async (IDemoClient demo) => await demo.GetAsync());

app.Run();

public interface IKubernetesTokenProvider
{
  Task<string> GetTokenAsync(CancellationToken cancellationToken);
}

// will read mounted token file
public class ClusterTokenProvider: IKubernetesTokenProvider
{
  private readonly string _tokenFilePath;

  public ClusterTokenProvider(string tokenFilePath)
  {
    _tokenFilePath = tokenFilePath;
  }

  public async Task<string> GetTokenAsync(CancellationToken cancellationToken)
  {
    return await File.ReadAllTextAsync(_tokenFilePath, cancellationToken);
  }
}

// for local development, will use kubernetes api to get token
public class LocalTokenProvider: IKubernetesTokenProvider
{
  private readonly IKubernetes _kubernetes;
  private readonly string _namespaceName;
  private readonly string _serviceAccountName;
  private readonly IList<string> _audiences;

  public LocalTokenProvider(string namespaceName, string serviceAccountName, IList<string> audiences, string? kubeConfigFilePath = null)
  {
    _namespaceName = namespaceName;
    _serviceAccountName = serviceAccountName;
    _audiences = audiences;
    _kubernetes = new Kubernetes(KubernetesClientConfiguration.BuildConfigFromConfigFile(kubeConfigFilePath));
  }

  public async Task<string> GetTokenAsync(CancellationToken cancellationToken)
  {
    var response = await _kubernetes.CoreV1.CreateNamespacedServiceAccountTokenAsync(new k8s.Models.Authenticationv1TokenRequest {
      Spec = new k8s.Models.V1TokenRequestSpec {
        Audiences = _audiences,
        ExpirationSeconds = 600
      }
    }, _serviceAccountName, _namespaceName, cancellationToken: cancellationToken);
    return response.Status.Token;
  }
}

public class BearerTokenHandler : DelegatingHandler
{
  private readonly IKubernetesTokenProvider _tokenProvider;

  public BearerTokenHandler(IKubernetesTokenProvider tokenProvider)
  {
    _tokenProvider = tokenProvider;
  }

  protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
  {
    if (!request.Headers.Contains("Authorization"))
    {
      // TODO: instead doing it each time may and should be cached till expired / or should it be done in token provider instead or should we have cached token provider
      request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", await _tokenProvider.GetTokenAsync(cancellationToken));
    }
    return await base.SendAsync(request, cancellationToken);
  }
}

// our client interface (using refit)
public interface IDemoClient
{
  [Get("/")]
  Task<IList<KeyValuePair<string, string>>> GetAsync();
}
