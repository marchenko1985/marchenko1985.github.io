# Read WordPress post titles from MySQL in C#

For this WinForms experiment I used MySQL Connector/NET 5.2.7. I referenced `MySql.Data.dll` from the connector’s `Binaries\.NET 2.0` directory and set **Copy Local** to **True** so the DLL traveled with the executable.

The example assumes a database called `wp4dev` with the default `wp_` prefix. Set `NOTES_MYSQL_CONNECTION` to a connection string for a read-only account. This query also returns drafts and revisions because they share the same table.

```csharp
using MySql.Data.MySqlClient;
using System;
using System.Text;
using System.Windows.Forms;

// Inside the form
void ShowPosts()
{
    var titles = new StringBuilder();
    using (var db = new MySqlConnection(Environment.GetEnvironmentVariable("NOTES_MYSQL_CONNECTION")))
    using (var cmd = db.CreateCommand())
    {
        cmd.CommandText = "SELECT ID, post_title FROM wp_posts ORDER BY ID";
        db.Open();
        using (var reader = cmd.ExecuteReader())
        {
            while (reader.Read())
                titles.AppendLine(string.Format("({0}) {1}", reader["ID"], reader["post_title"]));
        }
    }
    MessageBox.Show(titles.ToString());
}
```
