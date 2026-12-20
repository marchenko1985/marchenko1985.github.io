# Register WordPress theme settings for text, rich content and a logo

The [Settings API example](settings.php.txt) registers one option array, `example_theme_options`, under the group `example_options`. Use that group with `settings_fields`. The individual fields hold the slogan, contact details, copyright and logo.

![Theme settings with editor and image field](example.png)

The original theme snippet called a helper from another project. This version uses the getter defined by the example and filters the rendered rich text.

```php
<?php echo wp_kses_post(apply_filters('the_content', get_example_option('copyright'))); ?>
```

The validator fills defaults and checks filename extensions. A suffix alone cannot validate an uploaded image. Use WordPress media validation, keep an attachment ID and sanitize each field according to its type before storage.
