# Turn a keyword in a search snippet into a link with PHP

I wanted a list of phrases containing a keyword, with each occurrence linked to a chosen page. The original form used the Google AJAX Web Search API. I requested Russian results with `hl=ru&rsz=8`, collected `responseData.results[].content`, skipped the first entry in `cursor.pages` and followed each remaining `start` offset. Skipping that entry avoided fetching the first page twice.

![Original form and list of linked phrases](12.png)

That API has retired. The extraction step works independently on saved snippets. This version treats the keyword as literal text, including punctuation like the plus signs in `C++`. It escapes each piece of text before adding markup and uses a fixed, trusted destination.

```php
function linkedPhrases(array $snippets, string $keyword): array {
    if ($keyword === '') return [];
    $pattern = '/(' . preg_quote($keyword, '/') . ')/iu';
    $phrases = [];
    foreach ($snippets as $snippet) {
        $text = html_entity_decode(strip_tags($snippet), ENT_QUOTES, 'UTF-8');
        foreach (explode('.', $text) as $sentence) {
            $parts = preg_split($pattern, trim($sentence), -1, PREG_SPLIT_DELIM_CAPTURE);
            if (!$parts || count($parts) === 1) continue;
            $html = '';
            foreach ($parts as $i => $part) {
                $safe = htmlspecialchars($part, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
                $html .= $i % 2 ? '<a href="/notes/">' . $safe . '</a>' : $safe;
            }
            $phrases[] = $html . '.';
        }
    }
    return $phrases;
}

echo implode("\n", linkedPhrases(['Try <b>C++</b>. Next sentence.'], 'C++'));
```

The result is `Try <a href="/notes/">C++</a>.` Splitting on periods was a shortcut. It breaks abbreviations, decimals and keywords such as `.NET`.
