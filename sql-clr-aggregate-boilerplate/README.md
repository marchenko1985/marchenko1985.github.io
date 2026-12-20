# Implement a SQL CLR median aggregate with variable-length state

My first `Format.UserDefined` aggregate failed with `The size (0) for "Median.Median" is not in the valid range. Size must be -1 or a number between 1 and 8000.` The state contains a variable-length list, so I specified `MaxByteSize = -1` and implemented binary serialization.

`Accumulate` collects values, `Merge` combines partial groups and `Terminate` sorts to select the middle. The revised version skips NULL inputs and returns SQL NULL for an empty group.

```csharp
using Microsoft.SqlServer.Server;
using System;
using System.Collections.Generic;
using System.Data.SqlTypes;
using System.Linq;
using System.IO;

[Serializable]
[SqlUserDefinedAggregate(
		Format.UserDefined,              // because of List<double>
		IsInvariantToDuplicates = false, // receiving the same value again changes the result
		IsInvariantToNulls = true,       // skip NULL inputs
		IsInvariantToOrder = true,       // the order of the values doesn't affect the result
		IsNullIfEmpty = true,            // if no values are given the result is null
		MaxByteSize = -1                 // without this thing you will get "The size (0) for "Median.Median" is not in the valid range. Size must be -1 or a number between 1 and 8000." error
)]
public struct Median : IBinarySerialize
{
	public SqlDouble Terminate()
	{
		if (collection.Count == 0) return SqlDouble.Null;
		if (collection.Count % 2 == 0)
		{
			return collection.OrderBy(i => i).Skip(-1 + collection.Count / 2).Take(2).Average();
		}
		else
		{
			return collection.OrderBy(i => i).Skip(collection.Count / 2).FirstOrDefault();
		}
	}

	#region Boilerplate
	private List<double> collection;

	public void Init()
	{
		collection = new List<double>();
	}

	public void Accumulate(SqlDouble number)
	{
		if (!number.IsNull) collection.Add(number.Value);
	}

	public void Merge(Median mymed)
	{
		collection.AddRange(mymed.collection);
	}

	public void Read(BinaryReader reader)
	{
		var count = reader.ReadInt32();
		collection = new List<double>();
		for (var i = 0; i < count; i++)
		{
			collection.Add(reader.ReadDouble());
		}
	}

	public void Write(BinaryWriter writer)
	{
		writer.Write(collection.Count);
		foreach (var item in collection)
		{
			writer.Write(item);
		}
	}
	#endregion
}
```

With an approved assembly named `Median` and a type named `Median` in the global namespace, the registration and test are

```sql
CREATE AGGREGATE dbo.Median (@number float) RETURNS float
EXTERNAL NAME [Median].[Median];
GO
SELECT dbo.Median(x) FROM (VALUES (10.), (11.), (9.), (20.), (5.)) AS t(x);
```

Expect 10. Removing 5 leaves 10 and 11 in the middle, so the result is 10.5. The implementation retains every value and sorts the group. That cost matters more than the registration boilerplate on large inputs. See [the SQL CLR row example](../../../2014/12/sql-clr-split-string/README.md).
