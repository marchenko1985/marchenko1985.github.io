# Keep a WordPress video post in draft when its URL is missing or duplicated

I wanted editors to keep their work if validation failed. The `wp_insert_post_data` filter changed `post_status` to `draft` before WordPress wrote the post. A redirect flag let `admin_notices` explain the failure after the editor reloaded.

## Required URL

Check the submitted video URL before publication. A missing value keeps the draft and shows the required-field notice. Do not confuse an autosave or partial update that omitted the field with a request to clear it.

![Missing URL notice](required.png)

## Duplicate URL

Exclude the post being edited. Otherwise saving an unchanged URL finds its own metadata.

```php
$duplicate = $wpdb->get_var($wpdb->prepare(
    "SELECT post_id FROM $wpdb->postmeta
     WHERE meta_key = %s AND meta_value = %s AND post_id <> %d LIMIT 1",
    CPTWRCF_META_KEY, $url, $post_id
));
```

![Duplicate URL notice](unique.png)

The [original plugin](https://gist.github.com/mac2000/68721ed47567c469fc83) showed separate checks. Apply both rules to the same validated value. The query matches every post with that key, including drafts. Decide which statuses count and verify capabilities and nonces when saving metadata. A read followed by a write cannot enforce uniqueness across concurrent requests.
