# Select one undated RSS item per day in Yahoo Pipes

My input feed had no `pubDate` values. I treated its order as a schedule. For a stable list and a chosen start time, calculate a one-based position from elapsed seconds.

```text
position = floor((now - start) / 86400) + 1
```

![Date input, Unix timestamps, arithmetic, Truncate and Tail in Yahoo Pipes](117.png)

The Date Formatter used `%s` for Unix timestamps. Truncate kept the first `position` items and Tail returned the last of those. On day one that selects item one. After 24 hours it selects item two.

The same idea worked for a list of XML elements. The larger pipe also experimented with a loop, string replacements, date formatting and pseudo-random numbers.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<items>
    <item>Some text 1</item>
    <item>Some text 2</item>
    <item>Some text 3</item>
    <item>Some text 4</item>
    <!-- intervening items -->
    <item>Some text 1000</item>
</items>
```

![Extended XML-to-RSS workflow](28.png)

Before the start time, return nothing. Once the position passes the list length, Truncate and Tail alone keep returning the final item. Inserting items at the front changes the schedule. For local calendar days across daylight-saving changes, count calendar dates instead of 24-hour periods.
