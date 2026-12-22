# Turning a OneDrive folder into an iTunes video podcast

I had forgotten I built this until I found the React app in an old backup. In October 2016 I made a folder browser with three actions called `traverse`, `publish` and `put`. The idea was to pick a folder in OneDrive and get a single URL I could subscribe to in iTunes.

The surprising part was how little had to move. The videos stayed in their folders. The browser generated one small file, `itunes.xml`, and uploaded it beside them.

## From a folder to a list of episodes

The app requested a folder and its children from the OneDrive API. It put subfolder IDs at the end of a queue, so it visited the current level before going deeper. Only files whose MIME type was exactly `video/mp4` became episodes. An MP3 in the same folder was ignored.

Here is a reconstruction of that loop. The original expanded `children` on the folder request. Here `listChildren` should return all pages of children for one folder.

```js
async function collect(folderId, listChildren) {
  const queue = [folderId]
  const videos = []
  for (const id of queue) {
    for (const child of await listChildren(id)) {
      if (child.folder) queue.push(child.id)
      if (child.file?.mimeType === 'video/mp4') videos.push(child)
    }
  }
  return videos
}
```

## Why there were two publish steps

The feed reader needed a URL for the XML and a separate URL for every video. A signed-in browser could list my files, but iTunes would fetch them independently.

1. **Publish** requested an anonymous embed link for each video. The UI showed **put** only after every video had a URL.
2. **Put** built the RSS document, uploaded it as `itunes.xml` in the selected folder, looked up the new file ID and created a link for the XML itself.

This was the OneDrive-specific trick in both steps. The 2016 code requested `{ type: 'embed', scope: 'anonymous' }` from `/v1.0/drive/items/{id}/action.createLink` and rewrote the returned URL.

```js
const url = response.data.link.webUrl.replace('/embed?', '/download?')
```

The intent was to get the file bytes instead of a player page. I wouldn't rely on that URL shape today. Before subscribing, fetch the feed and an enclosure without the browser session. Check that one returns XML and the other returns playable video, including after redirects. Anyone with the anonymous feed URL could also get the video links. Only use that approach for material you intend to share.

## What went into itunes.xml

The folder name became the channel title. Each filename lost its final extension and became an episode title. The app used the browser's XML DOM and `XMLSerializer`. It assigned the first item today's date, the next yesterday's, and so on. That turned traversal order into a publication schedule without reading media metadata.

Here is a small example with invented URLs. I added a byte length and a stable GUID and used an RSS date format. The original omitted the length and GUID and used JavaScript's default date string.

```xml
<rss version="2.0">
  <channel>
    <title>Keyboard lessons</title>
    <link>https://example.org/lessons/</link>
    <description>Practice videos</description>
    <item>
      <title>Chords &amp; inversions</title>
      <guid isPermaLink="false">drive-1:item-42</guid>
      <pubDate>Sat, 15 Oct 2016 12:00:00 GMT</pubDate>
      <enclosure url="https://example.org/lessons/chords.mp4"
                 type="video/mp4" length="12345678" />
    </item>
  </channel>
</rss>
```

If rebuilding it, I would set titles with `textContent` so an ampersand in a filename survives serialization. I would also keep the first publication date for each drive and item ID. Otherwise regenerating the same feed tomorrow makes every episode look a day newer, and adding a file near the top can change dates all the way down.

The saved app generated a snapshot on demand. Adding a video to OneDrive alone did nothing until I ran the steps again. I found no record of which videos I used or how iTunes handled later refreshes.
