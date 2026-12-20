# Display random child pages in a WordPress sidebar

My `RndByPID` widget had three settings, a title, a parent page and a maximum number of links. `post_parent` selects direct children only. I borrowed the menu classes from the custom menu widget so the theme could reuse its styles.

This revision uses `get_posts` without advancing the main loop. A missing parent or a count of zero hides the widget. Random ordering can be expensive for a large set of children, and a page cache can keep the same selection visible across requests.

```php
<?php
/*
Plugin Name: RndByPID
Plugin URI: http://wordpress.org/
Description: List random child pages
Author: mac
Version: 1
*/

add_action( 'widgets_init', 'widgets_init_RndByPID' );

function widgets_init_RndByPID() {
    register_widget( 'RndByPID_Widget' );
}

class RndByPID_Widget extends WP_Widget {

    function __construct() {
        parent::__construct('rndbypid_widget', 'Random child pages');
    }

    function widget($args, $instance) {
        $pid = absint($instance['pid'] ?? 0);
        $count = absint($instance['nop'] ?? 0);
        if (!$pid || !$count) return;
        $pages = get_posts(array(
            'post_type' => 'page', 'post_status' => 'publish',
            'post_parent' => $pid, 'posts_per_page' => min(99, $count),
            'orderby' => 'rand'
        ));
        if (!$pages) return;
        echo $args['before_widget'];
        echo $args['before_title'], esc_html($instance['tit'] ?? ''), $args['after_title'];
        echo '<ul class="menu">';
        foreach ($pages as $page) {
            printf('<li class="menu-item"><a href="%s">%s</a></li>',
                esc_url(get_permalink($page)), esc_html(get_the_title($page)));
        }
        echo '</ul>', $args['after_widget'];
    }

    function update($new, $old) {
        return array('tit' => sanitize_text_field($new['tit']),
                     'pid' => absint($new['pid']), 'nop' => min(99, absint($new['nop'])));
    }

    function form($instance) {
        printf('<label>Title <input name="%s" value="%s"></label>',
            esc_attr($this->get_field_name('tit')), esc_attr($instance['tit'] ?? 'Random articles'));
        wp_dropdown_pages(array(
            'name' => $this->get_field_name('pid'), 'id' => $this->get_field_id('pid'),
            'selected' => absint($instance['pid'] ?? 0), 'show_option_none' => 'Select parent'
        ));
        printf('<label>Pages <input type="number" min="0" max="99" name="%s" value="%d"></label>',
            esc_attr($this->get_field_name('nop')), absint($instance['nop'] ?? 5));
    }
}
```
