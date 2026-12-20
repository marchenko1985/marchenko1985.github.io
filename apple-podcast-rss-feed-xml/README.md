# Listen to a chapter-based audiobook in Apple Podcasts via RSS

I had separate MP3 files and wanted offline playback and a record of which chapters I had finished. I served one RSS feed with one item per chapter and used Follow a Show by URL from the Library menu in Apple Podcasts.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd">
  <channel>
    <title>My Book</title>
    <link>https://example.org/book/</link>
    <description>One chapter per episode</description>
    <language>en-us</language>
    <itunes:type>serial</itunes:type>
    <itunes:image href="https://example.org/book/cover.jpg"/>
    <itunes:category text="Education"/>
    <itunes:explicit>false</itunes:explicit>
    <item>
      <title>Chapter 1</title>
      <itunes:episode>1</itunes:episode>
      <guid isPermaLink="false">book-01-chapter-01</guid>
      <enclosure url="https://example.org/book/01.mp3" length="498537" type="audio/mpeg"/>
    </item>
  </channel>
</rss>
```

Repeat the item with a unique, stable GUID and URL. Set length to the actual file size in bytes. The device must reach both the feed and audio when downloading. I used Nginx directly. A private subscription does not require a directory listing, but anyone who can reach an unprotected URL can fetch the files. Only share recordings you have permission to distribute.
