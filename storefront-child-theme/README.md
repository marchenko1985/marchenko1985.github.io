# Load a Storefront child stylesheet after WooCommerce styles

In my 2015 Storefront installation I got either the child stylesheet alone or duplicate styles. I deregistered the parent handle, registered it against the template directory and made the child depend on both parent and WooCommerce styles.

## wp-content/themes/storefront-child/style.css

```css
/*
    Theme Name:   My
    Theme URI:    https://example.com/storefront-child/
    Description:  Extending StoreFront
    Author:       Marchenko Alexandr
    Author URI:   http://marchenko1985.github.io
    Template:     storefront
    Version:      1.0.0
    License:      MIT
*/
```

## wp-content/themes/storefront-child/functions.php

```php
add_filter('storefront_credit_link', '__return_false');

function theme_enqueue_styles() {
    wp_deregister_style('storefront-style');
    wp_enqueue_style('storefront-style', get_template_directory_uri() . '/style.css' );
    wp_enqueue_style('storefront-child-style', get_stylesheet_uri(), ['storefront-style', 'storefront-woocommerce-style']);
}
add_action('wp_enqueue_scripts', 'theme_enqueue_styles');
```

The filename is `style.css`, singular. Check that `storefront-woocommerce-style` is registered before relying on it. WordPress can skip a stylesheet whose dependency is missing. Inspect the actual handles in the installed theme before replacing them.
