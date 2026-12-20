# Return nested SQL Server rows directly to C# with FOR XML and XmlSerializer

I was building a comma-separated list of categories in SQL just to split it again in C#. The intermediate result was already XML. Keeping it as XML preserved the structure and let me deserialize posts, authors and categories in one pass.

The [sample database](posts.sql.txt) has posts linked to authors and a many-to-many category relationship. Its setup drops sample objects. Use a disposable database.

## Shape the query for the serializer

```csharp
public class Post
{
    public int PostId { get; set; }
    public string Title { get; set; }
    public Author Author { get; set; }
    public Category[] Categories { get; set; }
}
```

```sql
SELECT
P.*,
(SELECT * FROM Authors AS A WHERE A.AuthorId = P.AuthorId FOR XML PATH(''), TYPE) AS Author,
(
    SELECT C.*
    FROM PostCategories AS PC
    INNER JOIN Categories AS C ON PC.CategoryId = C.CategoryId
    WHERE PC.PostId = P.PostId
    FOR XML PATH('Category'), TYPE
) AS Categories
FROM Posts AS P FOR XML PATH('Post'), ROOT('ArrayOfPost')
```

`TYPE` keeps nested queries as XML instead of escaped text. `PATH('')` suppresses an extra row wrapper around the author. The `Categories` alias supplies the collection property name, and each row inside it is a `Category`. Use `ArrayOfPost` for the default root of `List<Post>`. Define public Author and Category properties matching the projected columns.

```csharp
var serializer = new XmlSerializer(typeof(List<Post>));
using (var command = new SqlCommand(query, connection))
using (var reader = command.ExecuteXmlReader())
{
    var posts = (List<Post>)serializer.Deserialize(reader);
}
```

This assumes an open connection. For a list of strings, the default item name is `string`. An XML name or namespace mismatch can leave properties empty even when the XML is valid.

## Write, validate and transform

- The [write examples](write-examples.txt) pass serialized data to `SavePost` and use `nodes()` to read collections. See also [passing an order as XML](../../08/sql-sp-xml/README.md).
- The [typed XML example](schema.sql.txt) registers `ItemsSchema`. The invalid photo URL produced this error.

```text
Msg 6926, Level 16, State 1, Line 100
XML Validation: Invalid simple type value: 'http://example.com/photo1'. Location: /*:items[1]/*:item[1]/*:photo[1]
```

- My [SQL CLR experiment](transform.txt) exposed `XslCompiledTransform` through `ApplyXsltTransform` and returned HTML. The file combines historical C#, deployment SQL and output. It assumes a trusted stylesheet and a configured SQL CLR environment.

These are separate experiments. The simplest read path only needs the server query and `ExecuteXmlReader`.
