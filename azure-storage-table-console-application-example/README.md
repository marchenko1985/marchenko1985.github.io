# Insert and query an Azure Table entity in a C# console application

With the legacy `WindowsAzure.Storage` package and a running local Table emulator, create the table once and keep earlier rows when rerunning the sample.

```csharp
public class Person : TableEntity
{
    public string FirstName { get; set; }
    public string LastName { get; set; }
}
```

In `Main`, use a new row key for each insert.

```csharp
var account = CloudStorageAccount.Parse("UseDevelopmentStorage=true");
var table = account.CreateCloudTableClient().GetTableReference("persons");
table.CreateIfNotExists();
table.Execute(TableOperation.Insert(new Person {
    PartitionKey = "",
    RowKey = Guid.NewGuid().ToString("N"),
    FirstName = "Alex",
    LastName = "Example"
}));

foreach (var p in table.CreateQuery<Person>().Where(p => p.LastName == "Example"))
    Console.WriteLine(p.FirstName);
```

Only the partition and row keys form the primary index. Filtering solely on `LastName` scans the table. For frequent surname lookups, consider using the normalized surname as the partition key.
