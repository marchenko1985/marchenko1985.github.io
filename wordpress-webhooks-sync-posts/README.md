# Send rendered WordPress post content to a webhook

I tested WP Webhooks against an HTTP echo service behind a temporary ngrok tunnel. The plugin delivered raw `post_content`. My external system needed the HTML produced by WordPress content filters.

![WP Webhooks configuration and test delivery, step 1](image1.png)

![WP Webhooks configuration and test delivery, step 2](image2.png)

![WP Webhooks configuration and test delivery, step 3](image3.png)

This version of the plugin sends only the post ID and filtered content to a configured HTTPS receiver. It skips revisions, private posts and password-protected content. Define `POST_WEBHOOK_URL` in private configuration.

```php
<?php
/*
Plugin Name: Rendered post webhook
*/
add_action('post_updated', function ($id, $post) {
    if ($post->post_type !== 'post' || $post->post_status !== 'publish'
        || $post->post_password !== '' || wp_is_post_revision($id)
        || !defined('POST_WEBHOOK_URL')) {
        return;
    }
    $response = wp_safe_remote_post(POST_WEBHOOK_URL, [
        'headers' => ['Content-Type' => 'application/json'],
        'body' => wp_json_encode([
            'id' => $id,
            'html' => apply_filters('the_content', $post->post_content),
        ]),
        'timeout' => 5,
    ]);
    if (is_wp_error($response) || wp_remote_retrieve_response_code($response) >= 300) {
        error_log('Post webhook failed for ID ' . $id);
    }
}, 10, 2);
```

Filters can depend on the current request and theme. Compare output for a post containing a shortcode. `post_updated` alone misses initial inserts and this example sends no deletion event. A full sync also needs authenticated delivery, retry handling and a way to remove unpublished content.
