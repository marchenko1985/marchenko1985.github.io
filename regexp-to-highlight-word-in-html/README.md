# Highlighting a literal word without changing HTML attributes

The original C# regex tried to match surrounding tags and the keyword in one pass. A match in `href` or `class` could corrupt the markup. Split the problem at the HTML boundary.

For **plain text** destined for an HTML text node, escape the search term for the regex and encode the matched and unmatched text separately. Only the highlighting tags should become markup.

```csharp
static string Highlight(string text, string word)
{
    if (string.IsNullOrEmpty(word)) return WebUtility.HtmlEncode(text);
    var output = new StringBuilder();
    int start = 0;
    string pattern = @"\b" + Regex.Escape(word) + @"\b";
    foreach (Match m in Regex.Matches(text, pattern, RegexOptions.IgnoreCase))
    {
        output.Append(WebUtility.HtmlEncode(text.Substring(start, m.Index - start)));
        output.Append("<mark>").Append(WebUtility.HtmlEncode(m.Value)).Append("</mark>");
        start = m.Index + m.Length;
    }
    return output.Append(WebUtility.HtmlEncode(text.Substring(start))).ToString();
}
```

For existing HTML, use an HTML parser and insert `mark` elements around matches in text nodes. Skip scripts and styles. Avoid sending the whole document through this function, which would encode its tags. The word boundaries assume a term that starts and ends with word characters. A term like `C++` needs different boundary rules.
