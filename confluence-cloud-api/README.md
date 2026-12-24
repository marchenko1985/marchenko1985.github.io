# Update a Confluence Cloud page without losing the version number

My PowerShell and Python examples used the same read, edit and update sequence. Retrieve `body.storage` and `version` together. Keep the page title and advance its version exactly once. This example prepares a replacement body for a scratch page with the historical v1 API.

```powershell
$uri = "https://example.atlassian.net/wiki/rest/api/content/$pageId"
$page = Invoke-RestMethod -Uri "$($uri)?expand=body.storage,version" -Headers $headers
$payload = @{
    type = 'page'
    title = $page.title
    version = @{ number = $page.version.number + 1 }
    body = @{ storage = @{
        representation = 'storage'
        value = '<p>Hello World from PowerShell</p>'
    }}
} | ConvertTo-Json -Depth 8
```

Inspect the payload before sending a PUT to `$uri` with JSON content type. This replaces the entire body. For a small change, edit `$page.body.storage.value` while preserving the rest. On a conflict fetch the latest page and reapply the edit. In Python I used `json.dumps` for the same nested object.

`Content body cannot be converted to new editor format` is a separate failure. Check the [storage format](https://confluence.atlassian.com/doc/confluence-storage-format-790796544.html), escaping and supported markup before retrying.

## Generate a data dictionary from SQL Server

An older PowerShell script used the same update sequence once per database table. It collected column descriptions, foreign keys and team ownership from SQL Server. That let a developer document a column in the database and have the description appear on the next documentation run.

Here is a smaller reconstruction for one table. The left join keeps columns that nobody has documented yet. A table description has minor ID zero, while a column description uses its column ID.

```sql
SELECT c.name AS column_name, t.name AS type_name,
       CAST(ep.value AS nvarchar(4000)) AS description
FROM sys.columns AS c
JOIN sys.types AS t ON t.user_type_id = c.user_type_id
LEFT JOIN sys.extended_properties AS ep
  ON ep.class = 1 AND ep.major_id = c.object_id
 AND ep.minor_id = c.column_id AND ep.name = N'MS_Description'
WHERE c.object_id = OBJECT_ID(N'dbo.Orders', N'U')
ORDER BY c.column_id;
```

Given the result in `$columns`, build the storage fragment before sending anything. A description containing `A & B` or `amount < 0` must survive the XML parser.

```powershell
if (-not $columns) { throw 'No visible columns. Check the table and permissions.' }
$rows = foreach ($column in $columns) {
    $cells = foreach ($field in 'column_name', 'type_name', 'description') {
        $value = [System.Net.WebUtility]::HtmlEncode([string]$column.$field)
        "<td>$value</td>"
    }
    "<tr>$($cells -join '')</tr>"
}
$fragment = "<table><tbody>$($rows -join '')</tbody></table>"
```

The script looked up the page by space, parent and title. For a generated child page the Confluence query language expression looks like this.

```text
type = page AND space = DOCS AND parent = 12345 AND title = "dbo.Orders"
```

URL-encode the expression as the `cql` parameter of `GET /wiki/rest/api/content/search`. On a successful search with no matches, create the page under that parent. With one match, fetch its current version and use `$fragment` as the storage value above. Stop on ambiguous results. I'd put handwritten explanations on the parent so regenerating the table can never erase them.
