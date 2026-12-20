# How SortedSet decides whether two C# objects are duplicates

In .NET 4, `SortedSet<T>` uses its ordering comparison to decide membership. If two different objects compare as zero, the second insertion returns `false`. This example treats the user ID as the identity.

```csharp
using System;
using System.Collections.Generic;

public class User : IComparable<User>
{
    public int Id { get; private set; }
    public string Name { get; private set; }

    public User(int id, string name)
    {
        Id = id;
        Name = name;
    }

    public int CompareTo(User other)
    {
        return other == null ? 1 : Id.CompareTo(other.Id);
    }
}
```

Keep the ID stable while an object is in the set. Inside a console application's `Main` method:

```csharp
var users = new SortedSet<User> {
    new User(2, "user2"), new User(1, "user1"), new User(3, "user3")
};
Console.WriteLine(users.Add(new User(1, "duplicate")));
users.UnionWith(new[] { new User(3, "other"), new User(4, "user4") });
foreach (var user in users)
    Console.WriteLine("{0} {1}", user.Id, user.Name);
```

```text
False
1 user1
2 user2
3 user3
4 user4
```

The old example used LINQ `Union` and reused the same object references in both sets. That hid the distinction. LINQ's default equality for this class is reference equality, whereas `UnionWith` mutates the set using its ID comparison.
