# Map SQL Server XML columns to typed lists with SqlDataReader

The view returned one row per post. SQL Server had already grouped the child values into XML columns. Deserializing each column with the destination property type saved a second grouping pass in C#.

```text
| Name        | Type               |
| ----------- | ------------------ |
| Id          | int                |
| Title       | string             |
| CreatedAt   | DateTime           |
| Published   | bool               |
| PublishedAt | DateTime           |
| ListString  | List&lt;string&gt; |
| ListInt     | List&lt;int&gt;    |
| ListTag     | List&lt;Tag&gt;    |
```

```csharp
public class Tag
{
	public int Id { get; set; }
	public string Name { get; set; }
}

public class Post
{
	public int Id { get; set; }
	public string Title { get; set; }
	public bool Published { get; set; }
	public DateTime PublishedAt { get; set; }
	public DateTime CreatedAt { get; set; }

	public List<int> ListInt { get; set; }
	public List<string> ListString { get; set; }
	public List<Tag> ListTag { get; set; }
}
```

The [reader extension](SqlDataReaderExtensions.cs) caches writable properties. It strips underscores, trims whitespace and ignores case, so `published_at` maps to `PublishedAt`. It skips database nulls and unmatched columns. Ordinary values require an exact type match. For `SqlXml`, the root and element names must match the serializer contract (for example `ArrayOfString` for `List<string>`). Returning the same XML as `nvarchar` bypasses this branch.

Materialize the rows while the reader is open. My original iterator deferred execution until enumeration, so simply assigning it inside a `using` block did no work.

```csharp
var posts = new List<Post>();
using (var connection = GetSqlConnection())
using (var command = new SqlCommand(Query, connection))
{
    connection.Open();
    using (var reader = command.ExecuteReader())
        while (reader.Read()) posts.Add(reader.Map<Post>());
}
```
