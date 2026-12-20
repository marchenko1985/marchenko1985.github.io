# Create a WordPress post with custom fields over XML-RPC

I used WordPress’s bundled IXR client to copy content from one site to another. The receiving site expected `metaWeblog.newPost` and a list of key/value pairs for custom fields. The original example set `Price` and `Good` and assigned the category `Task`.

```php
<?php
// Run with WordPress loaded on the source site.
require_once ABSPATH . WPINC . '/class-IXR.php';
$client = new IXR_Client('https://destination.example/xmlrpc.php');
$post = [
    'title' => 'Example from the source site',
    'description' => 'Post body',
    'categories' => ['Task'],
    'custom_fields' => [
        ['key' => 'Price', 'value' => '22'],
        ['key' => 'Good', 'value' => 'YES']
    ]
];

$ok = $client->query('metaWeblog.newPost', 1, $login, $applicationPassword, $post, false);
if (!$ok) throw new RuntimeException($client->getErrorMessage());
$remoteId = $client->getResponse();
```

Supply the destination site ID and credentials from local configuration. The final `false` requests a draft. Check the category and custom fields on the destination before publishing. Save the returned ID because another `newPost` call creates another post.
