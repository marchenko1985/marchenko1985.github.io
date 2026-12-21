using System.Collections.Concurrent;
using System.Text;
using Microsoft.AspNetCore.Http.HttpResults;
using Microsoft.AspNetCore.Mvc;

var posts = new ConcurrentDictionary<int, Post>();

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddAuthentication();

var app = builder.Build();

app.MapGet("/", () => "Hello World!");

app.MapPost("/v1/posts", Results<Ok<Post>, UnauthorizedHttpResult, InternalServerError> ([FromHeader] string? authorization, [FromBody] Post post) =>
{
  if (string.IsNullOrEmpty(authorization) || !authorization.StartsWith("Basic "))
  {
    return TypedResults.Unauthorized();
  }
  var username = Encoding.UTF8.GetString(Convert.FromBase64String(authorization[6..])).Split(":").FirstOrDefault();
  if (string.IsNullOrEmpty(username))
  {
    return TypedResults.Unauthorized();
  }
  var id = posts.DefaultIfEmpty().Max(p => p.Key) + 1;
  var entity = post with { Id = id, Author = username };
  if (posts.TryAdd(id, entity))
  {
    return TypedResults.Ok(entity);
  }
  return TypedResults.InternalServerError();
});

app.MapGet("/v1/posts/{id}", Results<Ok<Post>, NotFound, UnauthorizedHttpResult> ([FromHeader] string? authorization, [FromRoute] int id) =>
{
  if (string.IsNullOrEmpty(authorization) || !authorization.StartsWith("Basic "))
  {
    return TypedResults.Unauthorized();
  }
  var username = Encoding.UTF8.GetString(Convert.FromBase64String(authorization[6..])).Split(":").FirstOrDefault();
  if (string.IsNullOrEmpty(username))
  {
    return TypedResults.Unauthorized();
  }
  if (!posts.TryGetValue(id, out var entity))
  {
    return TypedResults.NotFound();
  }
  if (entity.Author != username)
  {
    return TypedResults.Unauthorized();
  }
  return TypedResults.Ok(entity);
});

app.MapPut("/v1/posts/{id}", Results<Ok<Post>, NotFound, UnauthorizedHttpResult, InternalServerError> ([FromHeader] string? authorization, [FromRoute] int id, [FromBody] Post post) =>
{
  if (string.IsNullOrEmpty(authorization) || !authorization.StartsWith("Basic "))
  {
    return TypedResults.Unauthorized();
  }
  var username = Encoding.UTF8.GetString(Convert.FromBase64String(authorization[6..])).Split(":").FirstOrDefault();
  if (string.IsNullOrEmpty(username))
  {
    return TypedResults.Unauthorized();
  }
  if (!posts.TryGetValue(id, out var entity))
  {
    return TypedResults.NotFound();
  }
  if (entity.Author != username)
  {
    return TypedResults.Unauthorized();
  }

  var updated = entity with { Title = post.Title };
  if (posts.TryUpdate(id, updated, entity))
  {
    return TypedResults.Ok(updated);
  }
  return TypedResults.InternalServerError();
});

app.MapDelete("/v1/posts/{id}", Results<Ok, NotFound, UnauthorizedHttpResult, InternalServerError> ([FromHeader] string? authorization, [FromRoute] int id) =>
{
  if (string.IsNullOrEmpty(authorization) || !authorization.StartsWith("Basic "))
  {
    return TypedResults.Unauthorized();
  }
  var username = Encoding.UTF8.GetString(Convert.FromBase64String(authorization[6..])).Split(":").FirstOrDefault();
  if (string.IsNullOrEmpty(username))
  {
    return TypedResults.Unauthorized();
  }
  if (!posts.TryGetValue(id, out var entity))
  {
    return TypedResults.NotFound();
  }
  if (entity.Author != username)
  {
    return TypedResults.Unauthorized();
  }
  if (posts.TryRemove(id, out _))
  {
    return TypedResults.Ok();
  }
  return TypedResults.InternalServerError();
});

app.Run();

public record Post(int Id, string Title, string Author);
