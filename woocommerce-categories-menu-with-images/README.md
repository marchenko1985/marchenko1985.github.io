# Add thumbnails to top-level WooCommerce categories in the Storefront header

The [widget](widget.php.txt) built the product category list and passed a [custom walker](walker.php.txt) to it. The walker’s `start_el` checked `$depth === 0` before looking up `thumbnail_id`. Nested categories stayed text-only.

![Product category menu with images](woo-categories-menu-with-images.png)

## Register the widget

```php
add_action('widgets_init', function () {
    require_once(trailingslashit(get_stylesheet_directory()) . 'widgets/Trofi_Widget_Product_Categories_Menu.php');
    register_widget('Trofi_Widget_Product_Categories_Menu');
});
```

## Render it in the header

```php
add_action('init', function () {
    add_action('storefront_header', function () {
        the_widget('Trofi_Widget_Product_Categories_Menu');
    }, 60);
});
```

I fell back to a theme image when a category lacked a thumbnail. The archived walker also references an external placeholder. Prefer a local fallback, escape the displayed term name and URL, and check the current WooCommerce walker signature. The old `get_woocommerce_term_meta` call predates WordPress term metadata support.
