# Search two Wikipedia editions and rank exact titles first

I wanted up to three suggestions for selected text, looking in Russian and English. The first version sliced the combined list to the number of exact matches. That discarded every suggestion when there was no exact title. Collect both groups independently and apply the limit after merging.

```php
<?php
function topResults(array $exact, array $other): array {
    return array_slice(array_merge($exact, $other), 0, 3);
}

header('Content-Type: application/json; charset=utf-8');
$q = trim(is_string($_GET['q'] ?? null) ? $_GET['q'] : '');
if ($q === '') {
    echo '[]';
    exit;
}

$exact = $other = [];
foreach (['ru', 'en'] as $lang) {
    $params = http_build_query(['action' => 'opensearch', 'format' => 'json', 'search' => $q]);
    $ch = curl_init("https://{$lang}.wikipedia.org/w/api.php?" . $params);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT => 5,
        CURLOPT_USERAGENT => 'NotesLookup/1.0 (https://example.org/contact)'
    ]);
    $body = curl_exec($ch);
    if ($body === false || curl_getinfo($ch, CURLINFO_HTTP_CODE) !== 200) continue;
    $data = json_decode($body, true);
    foreach ($data[1] ?? [] as $i => $title) {
        if (!isset($data[3][$i])) continue;
        $item = ['title' => $title, 'lang' => $lang, 'url' => $data[3][$i]];
        if (mb_strtolower($title, 'UTF-8') === mb_strtolower($q, 'UTF-8')) {
            $exact[] = $item;
        } else {
            $other[] = $item;
        }
    }
}
echo json_encode(topResults($exact, $other));
```

This PHP endpoint needs cURL and mbstring. Replace the example contact URL with a real one. The OpenSearch response pairs titles at index 1 with URLs at index 3. If one edition fails, the other can still contribute. An empty list here doesn’t distinguish two failed requests from no matches.

In the original jQuery page, `selection` held the highlighted text. Pass it as a parameter so characters like `&` survive URL encoding.

```js
$.getJSON('wikipedia.php', { q: selection }, function (items) {
  var list = $('<ol>')
  items.forEach(function (item) {
    var link = $('<a>').attr('href', item.url).text(item.title + ' (' + item.lang + ')')
    list.append($('<li>').append(link))
  })
  $('#results').empty().append(list)
})
```
