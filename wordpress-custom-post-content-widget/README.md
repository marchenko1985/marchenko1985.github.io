# Select a custom WordPress post to display in a sidebar widget

I wanted an editor to choose an existing piece of text from a dropdown. The widget stores only its post ID, so editing the post changes the sidebar content wherever it appears.

## Register the content and the sidebar

In a classic theme’s `functions.php`, register the `txt` [post type](https://developer.wordpress.org/reference/functions/register_post_type/) and a named widget area. The original type was public, so its posts could also appear outside the widget.

```php
function register_post_type_txt() {
    register_post_type('txt',array(
            'label' => __('Text'),
            'public' => true,
            'supports' => array('title', 'editor')
    ));
}
add_action('init', 'register_post_type_txt');

add_action('widgets_init', function () {
    register_sidebar(array('name' => 'Home page text', 'id' => 'home_page_text'));
});
```

![Text post type in the WordPress manager](image01.png)

![Widget area for the home page](image11.png)

I tested the placement in `header.php` with `$postId = 50;` and `get_post($postId)` before switching to the widget. Current [get_post](https://developer.wordpress.org/reference/functions/get_post/) accepts a numeric ID directly. Render the sidebar where the selected content should appear.

```php
<?php dynamic_sidebar('home_page_text'); ?>
```

## Save the selection per widget

The part that tripped me up was naming the select element. `get_field_id` and `get_field_name` generate the identifiers for the current widget instance. A hard-coded field name can prevent WordPress from saving the selection.

This revision of `wp-content/plugins/custom-post-type-widget.php` uses the modern constructor, checks publication status again on display and handles a deleted post. The original site used qTranslate, which stored translations as comments within one post. I used `_e()` with that plugin. The example below uses the ordinary content filter and doesn’t reproduce the old translation setup.

```php
<?php
/**
    * Plugin Name: Custom Post Type Widget
    * Plugin URI: http://photowizard.com
    * Description: Widget to display custom post content
    * Version: 0.1
    * Author: mac
    * Author URI: http://photowizard.com.ua
    */

add_action( 'widgets_init', 'widgets_init_custom_post_type_widget' );

function widgets_init_custom_post_type_widget() {
    register_widget( 'Custom_Post_Type_Widget' );
}

class Custom_Post_Type_Widget extends WP_Widget {

    function __construct() {
        parent::__construct('custom_post_type_widget', 'Custom Post Type Widget');
    }

    function widget($args, $instance) {
        $id = absint($instance['txtId'] ?? 0);
        if (!$id) return;
        $item = get_post($id);
        if (!$item || $item->post_type !== 'txt' || $item->post_status !== 'publish'
            || post_password_required($item)) return;

        echo $args['before_widget'];
        echo apply_filters('the_content', $item->post_content);
        echo $args['after_widget'];
    }

    function update($new_instance, $old_instance) {
        return array('txtId' => absint($new_instance['txtId'] ?? 0));
    }

    function form($instance) {
        $id = absint($instance['txtId'] ?? 0);
        $items = get_posts(array(
            'post_type' => 'txt', 'post_status' => 'publish', 'numberposts' => -1
        ));
        printf('<select id="%s" name="%s" class="widefat">',
            esc_attr($this->get_field_id('txtId')),
            esc_attr($this->get_field_name('txtId')));
        echo '<option value="0">Select a post</option>';
        foreach ($items as $item) {
            printf('<option value="%d" %s>%s</option>', $item->ID,
                selected($id, $item->ID, false), esc_html(get_the_title($item)));
        }
        echo '</select>';
    }
}
```

![Widget settings with a dropdown of text posts](image21.png)
