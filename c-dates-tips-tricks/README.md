# Calculate how much of an interval falls in the previous month in C#

For a monthly report, use the first instant of this month as the exclusive end of last month. My original end time of 23:59:59 lost the last second of every month and omitted fractional timestamps after it.

```csharp
DateTime today = DateTime.Today;
DateTime end = new DateTime(today.Year, today.Month, 1);
DateTime start = end.AddMonths(-1);
```

Take the later start and earlier end. Clamp the result to zero for disjoint ranges. All inputs must use the same time basis and exclusive ends.

```csharp
public static double DaysInRange(DateTime reportStart, DateTime reportEnd,
                                 DateTime itemStart, DateTime itemEnd)
{
    DateTime start = itemStart > reportStart ? itemStart : reportStart;
    DateTime end = itemEnd < reportEnd ? itemEnd : reportEnd;
    return Math.Max(0, (end - start).TotalDays);
}
```

A noon start can produce half a day. The [sponsorship report](../dfp-cpd-report/README.md) used that fraction for prorating. This is elapsed date arithmetic, not a count of calendar dates touched.

For the two report formats I encountered, specify the format explicitly. Prefer a four-digit year when you control the input. The calendar’s two-digit-year cutoff determines the century for `yy`.

```csharp
var culture = System.Globalization.CultureInfo.InvariantCulture;
DateTime d1 = DateTime.ParseExact("6/23/11", "M/d/yy", culture);
DateTime d2 = DateTime.ParseExact("2011/07/01", "yyyy/MM/dd", culture);
```
