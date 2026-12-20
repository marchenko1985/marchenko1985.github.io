# Preview a YouTube playlist sync from Google Sheets

I used column A of Sheet1 as an ordered list of YouTube links and added a Sync menu with `onOpen`. The original script read 1,000 rows and immediately deleted anything absent. A truncated range, malformed link or failed page fetch could remove legitimate entries. I now separate the comparison from the edits.

Enable the advanced YouTube service in Apps Script and the YouTube Data API in the associated Cloud project. Run from an authorized menu handler. Pass a verified list of video IDs to this preview.

```javascript
function previewPlaylist(playlistId, wanted) {
  if (!wanted.length || wanted.some(id => !/^[\w-]{11}$/.test(id)) ||
      new Set(wanted).size !== wanted.length) throw Error('Check the sheet video IDs')
  const current = []
  let pageToken
  do {
    const page = YouTube.PlaylistItems.list('snippet', {playlistId, pageToken, maxResults: 50})
    for (const item of page.items || []) {
      current.push({itemId: item.id, videoId: item.snippet.resourceId.videoId,
                    position: item.snippet.position})
    }
    pageToken = page.nextPageToken
  } while (pageToken)
  return {
    insert: wanted.filter(id => !current.some(item => item.videoId === id)),
    extra: current.filter(item => !wanted.includes(item.videoId)),
    moved: current.filter(item => wanted.includes(item.videoId) &&
      wanted.indexOf(item.videoId) !== item.position)
  }
}
```

Read the actual used range. Extract IDs from watch and short URLs and flag unrecognized rows. Check for duplicate playlist entries and unavailable videos separately. Insertion uses a **video ID**, while updating or removing an entry uses the **playlist item ID**. Re-fetch positions after each set of changes. The first move can invalidate the rest of a saved plan.

[Browser API experiment](../youtube-data-api-from-javascript/README.md)
