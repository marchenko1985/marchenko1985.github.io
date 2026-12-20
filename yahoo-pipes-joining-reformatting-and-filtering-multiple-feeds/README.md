# Combine several feeds and remove duplicate titles in Yahoo Pipes

I combined Pocket, Delicious, Google Reader and YouTube feeds. A loop copied `title`, `link` and `pubDate` into a common item format. The remaining steps filtered out untitled entries, removed duplicates by title, sorted by publication date descending and truncated the result.

![Yahoo Pipes workflow from Fetch Feed through Loop, Filter, Unique, Sort and Truncate](pipe.png)

Yahoo Pipes has closed. When recreating the flow, sort before deduplicating if the newest copy should win. Two different stories can also have the same title, so prefer a stable ID or canonical link when one is available.
