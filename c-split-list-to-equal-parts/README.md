# Split a C# list into a fixed number of balanced partitions

My first loop used `Ceiling(count / partitions)` as a fixed chunk size. With ten items and four partitions that gave 3, 3, 3, 1. To keep the sizes within one item of each other, assign the remainder to the first few partitions.

```csharp
public static List<T>[] Partition<T>(List<T> list, int totalPartitions)
{
    if (list == null) throw new ArgumentNullException("list");
    if (totalPartitions < 1) throw new ArgumentOutOfRangeException("totalPartitions");

    var result = new List<T>[totalPartitions];
    int size = list.Count / totalPartitions;
    int extra = list.Count % totalPartitions;
    int offset = 0;
    for (int i = 0; i < totalPartitions; i++)
    {
        int length = size + (i < extra ? 1 : 0);
        result[i] = list.GetRange(offset, length);
        offset += length;
    }
    return result;
}
```

Ten items now produce 3, 3, 2, 2 in the original order. Two items split four ways produce 1, 1, 0, 0. Each list is a separate shallow copy.
