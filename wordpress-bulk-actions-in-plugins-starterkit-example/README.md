# Show progress for a WordPress bulk action with one AJAX call per item

The [admin plugin example](bulk.php.txt) sends one index at a time. The JavaScript `action` value `bulk_process` selects the PHP hook `wp_ajax_bulk_process`. The handler sleeps for a random interval and deliberately throws `Wrong id` for index 2 so the error path can be exercised.

`bulk_update` updates the progress display, `calculateMetrics` estimates time remaining and `bulk_finish` handles completion. Closing the tab interrupts this client-driven loop. For real work, keep a durable record of completed IDs so retries cannot repeat a change.

The nonce helps protect against cross-site request forgery. Check the user’s capability separately before doing any work. See [WordPress AJAX](https://developer.wordpress.org/plugins/javascript/ajax/) and [admin script loading](https://developer.wordpress.org/reference/functions/wp_enqueue_script/).
