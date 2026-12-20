# Separate plain reviews from TinyMCE content in Drupal 6

I needed visitors to submit plain reviews while editors could use rich text. Drupal input formats controlled what reached the page. The editor toolbar only controlled what was convenient to enter.

## Plain reviews

Make the plain format the default. Enable the HTML filter with no allowed tags and run it before the line break converter. Reversing them strips the paragraphs that Drupal just generated.

![Default input format, step 1](115.png)

## Rich text for editors

Grant the rich format only to the editor role. TinyMCE creates its own paragraphs, so skip the line break converter. Align the allowed HTML with the buttons editors use. Test by saving and reopening a page.

![Rich text configuration, step 2](27.png)

![Rich text configuration, step 3](33.png)

![Rich text configuration, step 4](42.png)

[Better Formats](https://www.drupal.org/project/better_formats) let me prioritize the editor role over authenticated users for defaults, collapse the format selector and hide help text. Hiding controls leaves permissions unchanged.

![Role and format settings, step 5](52.png)

![Role and format settings, step 6](61.png)

![Role and format settings, step 7](72.png)

Install TinyMCE in `sites/all/libraries/tiny` with the matching language pack. Configure a [Wysiwyg](https://www.drupal.org/project/wysiwyg) profile for the rich format. I also used [Wysiwyg Template](https://www.drupal.org/project/wysiwyg_template) and [Button Order](https://www.drupal.org/project/wysiwyg_button_order).

![Editor profile, step 8](81.png)

![Editor profile, step 9](91.png)

## Files and images

Grant editors the ImagePicker permission. I tried [ImagePicker](https://www.drupal.org/project/imagepicker) and [FilePicker](https://www.drupal.org/project/filepicker) alongside ImageAPI, ImageCache and ImageCache Actions. I couldn’t integrate ImagePicker with the image processing I needed and ended up writing `upload_insert`.

![File and image settings, step 10](121.png)

![File and image settings, step 11](131.png)

## Source editing

I used CodeMirror for syntax highlighting and tabs in PHP source. Extract the [original adapter files](wysiwyg.zip) into the Wysiwyg module and install CodeMirror separately in `sites/all/libraries/codemirror`. See [the adapter callbacks](../drupal-wysiwyg-codemirror/README.md). Keep executable PHP out of user input formats.

![CodeMirror editor, step 12](116.png)

Background reading from the experiment was [Drupal input formats and filters](https://www.lullabot.com/articles/drupal-input-formats-and-filters).
