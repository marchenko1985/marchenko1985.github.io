# Insert ImageCache thumbnails in Drupal 6 and open originals in Shadowbox

I used [Image Browser](https://www.drupal.org/project/imagebrowser) 6.x-2.x-dev with Wysiwyg, jquery_update, Views, ImageCache and ImageAPI. Configure ImageCache presets first. Restrict which sizes editors can insert and separately allow visitors to view the resulting presets.

![Image Browser permissions, step 1](120.png)

Set insertion styles and defaults at `/admin/settings/imagebrowser`.

![Image Browser defaults, step 2](35.png)

![Image Browser defaults, step 3](44.png)

Enable the Image Browser filter for the editor’s format at `/admin/settings/filters`. I tried it first and last. Both displayed the image in my setup. Check the final markup against the format’s HTML restrictions.

![Filter settings, step 4](54.png)

![Filter settings, step 5](63.png)

Enable **Image Browser** at `/admin/settings/wysiwyg/profile` and check for its toolbar button as an editor.

![Wysiwyg toolbar, step 6](210.png)

![Wysiwyg toolbar, step 7](73.png)

For [Shadowbox](https://www.drupal.org/project/shadowbox), select **Enable for all image links** at `/admin/settings/shadowbox/automatic`. The inserted thumbnail needs a link to the full image for Shadowbox to open.

![Shadowbox automatic handling, step 8](83.png)

My 2011 Drush Make file needed this development branch.

```ini
projects[shadowbox][version] = "4.x-dev"
```
