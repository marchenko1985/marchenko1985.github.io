# Generating “Did you mean?” suggestions one edit away in C#

The original ASP.NET experiment compared a misspelled word with names in a `Synonymous` table. The candidate list comes from four operations on the input. Delete a character, replace one, transpose two neighbors or insert a character, including after the last one.

This version separates candidate generation from lookup. A set collapses repeated candidates, and removing the original skips no-op replacements.

```csharp
static HashSet<string> Candidates(string word)
{
    const string alphabet = "abcdefghijklmnopqrstuvwxyz";
    var edits = new HashSet<string>(StringComparer.Ordinal);

    for (int i = 0; i < word.Length; i++)
    {
        edits.Add(word.Substring(0, i) + word.Substring(i + 1));

        foreach (char item in alphabet)
        {
            edits.Add(word.Substring(0, i) + item + word.Substring(i + 1));
        }

    }

    for (int i = 0; i < word.Length - 1; i++)
    {
        edits.Add(word.Substring(0, i) + word[i + 1] + word[i] + word.Substring(i + 2));
    }

    for (int i = 0; i < word.Length + 1; i++)
    {
        foreach (char item in alphabet)
        {
            edits.Add(word.Substring(0, i) + item + word.Substring(i));
        }
    }

    edits.Remove(word);
    return edits;
}
```

For `teh`, swapping the last two letters produces `the`. Given a dictionary of lowercase words and their frequencies, a deterministic suggestion is:

```csharp
var suggestion = Candidates("teh")
    .Where(frequency.ContainsKey)
    .OrderByDescending(w => frequency[w])
    .ThenBy(w => w, StringComparer.Ordinal)
    .FirstOrDefault();
```

The old query concatenated candidates into `IN (...)` and selected `TOP 1` without an ordering. If the dictionary lives in SQL Server, pass the candidates as data, for example through a table-valued parameter. Rank the matches explicitly and HTML-encode the suggestion before displaying it.

The alphabet here is lowercase ASCII. Normalize the dictionary and input consistently. A Cyrillic dictionary needs its own alphabet for insertions and replacements.
