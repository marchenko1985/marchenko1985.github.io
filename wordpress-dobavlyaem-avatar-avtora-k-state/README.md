# Showing the post author’s avatar in a WordPress theme

Inside the Loop, pass the current post author's user ID to [get_avatar()](https://developer.wordpress.org/reference/functions/get_avatar/). It returns the image markup, so echo the result.

```php
<?php echo get_avatar( get_the_author_meta( 'ID' ), 48 ); ?>
```

The second argument requests a 48-pixel avatar. The original snippet used the deprecated `get_the_author_email()`. Passing the ID lets WordPress resolve the author and use its configured avatar provider, typically Gravatar. If nothing appears, check the avatar display setting under Settings → Discussion.
