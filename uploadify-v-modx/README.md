# Queue multiple uploads in the old MODX file manager

Uploading a folder of files one at a time was cumbersome. I added Uploadify 2.1.0 and jQuery 1.3.2 to the manager. The important part was refreshing the listing only after the whole queue succeeded. The original manager didn’t update it asynchronously.

In `/manager/actions/files.dynamic.php`, near line 520 in my version, I hid the existing `index.php?a=31` upload form and placed the queue above it. The scripts and Flash uploader lived under `/assets/modules/uploadify/`.

```js
// Options passed to Uploadify alongside the uploader and script paths
var fileCount = 0
var queueOptions = {
  queueID: 'fileQueue',
  auto: true,
  multi: true,
  onSelectOnce: function (event, data) {
    fileCount = data.fileCount
  },
  onAllComplete: function (event, data) {
    if (data.filesUploaded === fileCount) {
      setTimeout(function () { window.location.reload() }, 500)
    }
  }
}
```

The 500 ms delay was a UI workaround. A smaller success count left the queue visible so a failed upload wouldn’t disappear on refresh.

Uploadify depended on Flash. I’ve omitted the old `uploadify.php` handler because it accepted a destination folder and filename from the request without checking permissions. A replacement needs to use the manager’s authenticated upload handling and enforce the destination on the server.
