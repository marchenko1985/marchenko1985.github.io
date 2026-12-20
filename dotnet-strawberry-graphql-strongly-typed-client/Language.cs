using demo;
using StrawberryShake;

var builder = WebApplication.CreateBuilder(args);

builder.Services
     .AddDraculaClient()
     .ConfigureHttpClient((serviceProvider, client) =>
     {
         client.BaseAddress = new Uri("https://example.org/graphql");
         if (LangOperation.Value != null)
         {
             client.DefaultRequestHeaders.Add("Accept-Language", LangOperation.Value);
         }
     });

var app = builder.Build();

var client = app.Services.GetRequiredService<IDraculaClient>();

var defaultBehavior = await client.GetCity.ExecuteAsync("1");
Console.WriteLine(defaultBehavior.Data.City.Name); // Киев

var acceptedLanguage = await LangOperation.Run("en", token => client.GetCity.ExecuteAsync("1", token));
Console.WriteLine(acceptedLanguage.Data.City.Name); // Kiev

var t1 = Task.Run(async () =>
{
    var scopedClient = app.Services.GetRequiredService<IDraculaClient>();
    var result = await LangOperation.Run("en", token => scopedClient.GetCity.ExecuteAsync("1", token));
    Console.WriteLine("t1(en): " + result.Data.City.Name); // t1(en): Kiev
});

var t2 = Task.Run(async () =>
{
    var scopedClient = app.Services.GetRequiredService<IDraculaClient>();
    var result = await LangOperation.Run("uk", token => scopedClient.GetCity.ExecuteAsync("1", token));
    Console.WriteLine("t2(uk): " + result.Data.City.Name); // t2(uk): Київ
});

await Task.WhenAll(t1, t2);

public static class LangOperation
{
    private static readonly AsyncLocal<string> Store = new();
    public static string? Value => Store.Value;
    public static async Task<IOperationResult<TResultData>> Run<TResultData>(string language, Func<CancellationToken, Task<IOperationResult<TResultData>>> implementation) where TResultData : class
    {
        var previous = Store.Value;
        Store.Value = language;
        try { return await implementation(CancellationToken.None); }
        finally { Store.Value = previous; }
    }
}
