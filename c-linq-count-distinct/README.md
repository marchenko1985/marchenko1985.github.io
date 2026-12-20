# Counting occurrences and summing by a composite key in LINQ

`Distinct().Count()` would give one number, 3. To get a frequency table, group by the value and count each group. Here `a` occurs three times, `b` twice and `c` once.

```csharp
//var list = new List<string> { "a", "b", "a", "c", "a", "b" };
var list = new object[] { "a", "b", "a", "c", "a", "b" };
var q = from x in list
    group x by x into g
    let count = g.Count()
    orderby count descending
    select new { Value = g.Key, Count = count };

StringBuilder sb = new StringBuilder();
foreach (var x in q) {
    sb.AppendLine("Value: " + x.Value + " Count: " + x.Count);
}
MessageBox.Show(sb.ToString());
```

## Summing page views by browser and version

Use both fields in the grouping key. Grouping only by browser would combine Opera 9 and Opera 10. The class belongs at type scope and the query belongs in a separate method.

```csharp
public class slice
{
    public slice(string Browser, int BrowserVersion, int PageViews)
    {
        browser = Browser;
        browserVersion = BrowserVersion;
        pageViews = PageViews;
    }
    public string browser;
    public int browserVersion;
    public int pageViews;
}

List<slice> list = new List<slice>();
list.Add(new slice("Opera", 9, 1));
list.Add(new slice("Opera", 9, 1));
list.Add(new slice("Opera", 10, 1));
list.Add(new slice("Chrome", 6, 1));
list.Add(new slice("Chrome", 6, 1));
list.Add(new slice("Chrome", 7, 1));

var q = from x in list
    group x by new { x.browser, x.browserVersion } into g
    select new slice(g.Key.browser, g.Key.browserVersion, g.Sum(s => s.pageViews));

StringBuilder sb = new StringBuilder();
foreach (var x in q) {
    sb.AppendLine("browser: " + x.browser + " browserVersion: " + x.browserVersion+" pageViews: "+x.pageViews);
}

MessageBox.Show(sb.ToString());
```

The four distinct browser/version pairs produce four rows.

```
browser: Opera browserVersion: 9 pageViews: 2
browser: Opera browserVersion: 10 pageViews: 1
browser: Chrome browserVersion: 6 pageViews: 2
browser: Chrome browserVersion: 7 pageViews: 1
```

Every input row happens to have one page view. Change the first Opera 9 row to five views and the group still contains two rows, but the sum becomes six.
