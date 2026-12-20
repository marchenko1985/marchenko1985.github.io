# Select Flickr photos with jQuery JSONP and Knockout 2

The [photo picker](picker.html.txt) maintains separate `previewImages` and `selectedImages` observable arrays. Updating search results can replace the previews without clearing the selection.

`$.getJSON` recognizes `jsoncallback=?` and supplies a callback name for Flickr’s public feed. The response executes as script in the page. Only a trusted endpoint can safely be used that way.

This 2012 demo references HTTP scripts and a Bootstrap modal plugin. Those dependencies may fail on HTTPS pages. For a new picker, prefer a JSON endpoint that permits cross-origin reads and handle failed or out-of-order searches.
