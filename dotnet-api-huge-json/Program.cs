using System.Text.Json;
using System.Text.Json.Serialization;

var builder = WebApplication.CreateBuilder(args);

var app = builder.Build();

app.MapGet("/", () => "Hello World!");

/*
curl -s -X POST localhost:5000/demo -H 'Content-Type: application/json' -d @movies.json
*/
app.MapPost("/demo", async (HttpRequest request, HttpResponse response) => {
    using var reader = new StreamReader(request.Body);
    using var json = JsonDocument.Parse(await reader.ReadToEndAsync());

    if (json.RootElement.ValueKind != JsonValueKind.Array)
    {
        response.StatusCode = StatusCodes.Status400BadRequest;
        return;
    }

    foreach (var element in json.RootElement.EnumerateArray())
    {
        try
        {
            var id = element.GetProperty("id").GetInt32();
            var movie = JsonSerializer.Deserialize<Movie>(element.GetRawText());
            Console.WriteLine($"Received movie: {id} - {movie?.Title} {movie?.Year}");
        }
        catch (KeyNotFoundException ex)
        {
            Console.WriteLine("KeyNotFoundException: " + ex.Message);
            Console.WriteLine(element.GetRawText());
        }
        catch (InvalidOperationException ex)
        {
            Console.WriteLine("InvalidOperationException: " + ex.Message);
            Console.WriteLine(element.GetRawText());
        }
    }

    response.StatusCode = StatusCodes.Status200OK;
});


app.MapPost("/second", async (HttpRequest request) =>
{
    using var reader = new StreamReader(request.Body);
    using var json = JsonDocument.Parse(await reader.ReadToEndAsync());

    foreach (var element in json.RootElement.EnumerateArray())
    {
        if (element.TryGetProperty("id", out var idProperty) &&
            element.TryGetProperty("title", out var titleProperty) &&
            element.TryGetProperty("year", out var yearProperty))
        {
            var id = idProperty.GetInt32();
            var title = titleProperty.GetString();
            var year = yearProperty.GetInt32();

            Console.WriteLine($"Received movie: {id} - {title} {year}");
        }
        else
        {
            Console.WriteLine("Error processing movie");
        }
    }
});

/*
curl -s -X POST localhost:5000/ndjson -H 'Content-Type: application/x-ndjson' -d '{ "id": 1, "title": "The Shawshank Redemption", "year": 1994 }
{"id": 2, "title": "The Godfather", "year": 1972}
{ "title": "Hello World", "body": "mac was here" }
{ "id": 3, "title" : "The Dark Knight", "year": 2008 }
{ "id": "ISBN1", "title": "The Lord of the Rings", "year": 1954 }
{"id": 4, "title": "The Godfather: Part II", "year": 1974}
'
*/
app.MapPost("/ndjson", async (HttpRequest request, HttpResponse response, CancellationToken token) =>
{
    response.StatusCode = StatusCodes.Status200OK;
    response.Headers.ContentType = "text/event-stream"; // Chrome likes that more than "application/x-ndjson" and display results as they appear
    // response.Headers.TransferEncoding = "chunked"; // dotnet do not like that, response will be empty

    await response.StartAsync(token);

    using var reader = new StreamReader(request.BodyReader.AsStream());
    while (await reader.ReadLineAsync(token) is { } line)
    {
        try
        {
            var movie = JsonSerializer.Deserialize<Movie>(line);
            Console.WriteLine($"Received movie: {movie?.Id} - {movie?.Title} {movie?.Year}");
            await response.WriteAsync($"{JsonSerializer.Serialize(new { id = movie?.Id, message = "OK" })}\r\n", token);
        }
        catch (JsonException ex)
        {
            Console.WriteLine("InvalidOperationException: " + ex.Message + ", Line: " + line);
            await response.WriteAsync($"{JsonSerializer.Serialize(new { id = 0, message = ex.Message, line })}\r\n", token);
        }
    }
    await response.CompleteAsync();
});

app.Run();

public record Movie {
    [JsonPropertyName("id")]
    public int Id { get; init; }

    [JsonPropertyName("title")]
    public required string Title { get; init; }

    [JsonPropertyName("year")]
    public int Year { get; init; }
}
