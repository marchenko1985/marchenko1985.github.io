# Build a shallower OR expression by pairing conditions in LINQ

I found a comment in a small C# experiment from September 2020. It said `// too deep` above a call to `Aggregate`. I don't remember what consumed the generated filter, but the problem is easy to see with five conditions.

```text
Aggregate    ((((A OR B) OR C) OR D) OR E)
Pairwise     (((A OR B) OR (C OR D)) OR E)
```

Both expressions contain four ORs. In the first one, every step wraps the entire result so far in another pair of parentheses. In the second, I can combine C and D independently of A and B.

## One pass at a time

The trick in the original code was integer division. Number the terms from zero and group by `index / 2`. The group numbers are `0, 0, 1, 1, 2`. Combine each group, then repeat with the shorter list.

```text
Start     A                 B          C          D          E
Pass 1    (A OR B)          (C OR D)   E
Pass 2    ((A OR B) OR (C OR D))       E
Pass 3    (((A OR B) OR (C OR D)) OR E)
```

Here is a standalone version. My original loop wrapped even a group of one in parentheses. This version carries the unpaired term forward unchanged and rejects an empty input so the caller has to decide what an empty filter means.

```csharp
using System;
using System.Collections.Generic;
using System.Linq;

var terms = new[] { "A", "B", "C", "D", "E" };
Console.WriteLine(terms.Aggregate((a, b) => $"({a} OR {b})"));
Console.WriteLine(PairwiseOr(terms));

static string PairwiseOr(IEnumerable<string> terms)
{
    var level = terms.ToList();
    if (level.Count == 0)
        throw new ArgumentException("Expected at least one condition.", nameof(terms));

    while (level.Count > 1)
    {
        level = level
            .Select((term, index) => new { term, index })
            .GroupBy(item => item.index / 2)
            .Select(group => group.Count() == 1
                ? group.First().term
                : "(" + string.Join(" OR ", group.Select(item => item.term)) + ")")
            .ToList();
    }

    return level[0];
}
```

The original terms looked like `(k=1 AND p=1)`. Keep each compound condition grouped so it travels through the passes as one unit. The code builds text from already prepared expressions. Keep user-supplied values in parameters if the destination is SQL.

## What changes at 1,024 terms?

Count only the nesting added by the ORs. A single term has depth zero. The left fold adds one level per additional term. Pairing reduces the number of remaining groups by roughly half per pass, rounding up.

| Terms | Left fold depth | Pairwise depth |
| ---: | ---: | ---: |
| 1 | 0 | 0 |
| 5 | 4 | 3 |
| 1,024 | 1,023 | 10 |
| 1,025 | 1,024 | 11 |

Both approaches still emit exactly `n - 1` ORs. If the consumer limits the number of clauses, pairing won't help. If it limits nesting, the difference can be substantial. And if it accepts a flat list of conditions joined by OR, I would just use `string.Join(" OR ", terms)`.

The same pairing trick works for other associative operations. Try it with subtraction and you can change the answer just by moving the parentheses.
