# Split comma-separated integers into rows with a SQL CLR function

My SQL Server function skipped invalid tokens and returned no rows for SQL NULL. The first version used `SqlInt32.MinValue` as a failure marker. That silently discarded the valid value `-2147483648`. Yielding successful parses directly preserves it and removes the LINQ dependency.

In a Visual Studio SQL Database Project I used a SQL CLR table-valued function. `FillRow` maps each boxed integer to the output column.

```csharp
using System;
using System.Data.SqlTypes;
using Microsoft.SqlServer.Server;
using System.Collections;
using System.Collections.Generic;

public partial class UserDefinedFunctions
{
    [SqlFunction(
        FillRowMethodName = "FillRow",
        TableDefinition = "item INT"
    )]
    public static IEnumerable SafeSplitCommaSeparatedIntegers(SqlString text)
    {
        if (text.IsNull) yield break;
        foreach (string part in text.Value.Split(','))
        {
            int value;
            if (int.TryParse(part.Trim(), out value)) yield return value;
        }
    }

    public static void FillRow(Object input, out SqlInt32 output)
    {
        output = new SqlInt32((int)input);
    }
}
```

```sql
SELECT * FROM [dbo].[SafeSplitCommaSeparatedIntegers](' 1 ,2, 3,a,') WHERE item > 1;
```

```text
+------+
| item |
+------+
| 2    |
| 3    |
+------+
```

The filter removes 1. The letter and trailing empty token fail parsing. SQL does not guarantee row order without `ORDER BY`. On SQL Server versions with `STRING_SPLIT`, consider combining it with `TRY_CONVERT` after removing blank tokens.
