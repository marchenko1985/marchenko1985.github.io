# Insert a Picasa gallery into WordPress with a TinyMCE button

I wanted editors to choose an album without copying photo URLs into a post. The [Embed Picasa Album 1.1 plugin](http://code.google.com/p/embpicasa/) used the classic WordPress editor, its jQuery UI dialog and Zend GData. The post stored only a shortcode.

```text
[embpicasa id="12345"]
```

## How the editor and the public page shared the album ID

1. An activation hook populated defaults. The settings page registered the account, thumbnail size, full image size and crop options through `admin_init`.
2. The plugin added a TinyMCE button via `mce_external_plugins` and `mce_buttons`. A dialog in `admin_footer` populated the album selector from the user feed.
3. The dialog inserted the shortcode at the caret. The visual and plain-text editors used different insertion functions.
4. `add_shortcode('embpicasa', 'add_embpicasa_shortcode')` registered the public renderer. It read the album ID and built thumbnail links from the album feed.

```js
var albumId = jQuery('#embpicasa_dlg_content_album').val()
if (/^[0-9]+$/.test(albumId)) {
  var shortcode = '[embpicasa id="' + albumId + '"]'
  if (ed && !ed.isHidden()) {
    ed.execCommand('mceInsertContent', false, shortcode)
  } else {
    edInsertContent(edCanvas, shortcode)
  }
}
```

Here `ed` is the active TinyMCE editor and `edCanvas` is the old text editor’s textarea. The [Zend GData example](../zend-gdata-retrive-picasa-albums-and-their-photos/README.md) explains the album ID and fixes the repeated photo loop that also appeared in this plugin.

![Original WordPress plugin screen](screenshot-1.png)

![Picasa integration in the classic editor](screenshot-2.png)

![Original album workflow](screenshot-3.png)

The shortcode kept the post small but made rendering depend on Picasa. After the service retired, the ID alone couldn’t recover the photos. For an archive, keep copies of the images or a durable mapping to local media. The old plugin stored account credentials in WordPress options. I’ve omitted that authentication code.
