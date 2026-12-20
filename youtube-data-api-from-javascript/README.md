# Read YouTube playlist items from a browser without a client library

The goal was to manage my own list of videos to watch. I tried calling the YouTube Data API directly with fetch. The first version parsed OAuth credentials from the URL fragment. Today I would obtain a user access token through Google Identity Services and keep it in memory.

```javascript
async function readPlaylist(playlistId, accessToken) {
  const url = new URL('https://www.googleapis.com/youtube/v3/playlistItems')
  url.searchParams.set('part', 'snippet')
  url.searchParams.set('playlistId', playlistId)
  url.searchParams.set('maxResults', '50')
  const items = []
  while (true) {
    const response = await fetch(url, {
      headers: { Authorization: 'Bearer ' + accessToken }
    })
    if (!response.ok) throw Error('YouTube API HTTP ' + response.status)
    const page = await response.json()
    items.push(...(page.items || []))
    if (!page.nextPageToken) return items
    url.searchParams.set('pageToken', page.nextPageToken)
  }
}
```

Use the read-only YouTube scope for listing. `items[i].id` identifies a playlist entry. `items[i].snippet.resourceId.videoId` identifies its video. Inserting a video requires a write scope and a `snippet` with the target playlist ID and a `youtube#video` resource ID. Never put a client secret in browser code.

The [Sheets version](../google-sheets-youtube-playlist/README.md) gave me the editing interface I wanted. [Playlist API reference](https://developers.google.com/youtube/v3/docs/playlistItems)
