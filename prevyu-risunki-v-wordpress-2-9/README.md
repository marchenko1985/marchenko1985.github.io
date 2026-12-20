# Enabling featured images in a WordPress 2.9 theme

WordPress 2.9 introduced built-in post thumbnails. A classic theme needs two pieces. First, enable support in `functions.php` so the editor can assign an image.

```php
add_theme_support( 'post-thumbnails' );
```

Then render the assigned image inside the Loop in the relevant template.

```php
<?php the_post_thumbnail( 'thumbnail', array( 'class' => 'alignleft' ) ); ?>
```

`the_post_thumbnail()` works without arguments. The first argument can also be a size such as `array( 200, 200 )`. That requests a bounding box and does not guarantee a square crop.
