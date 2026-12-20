# Compare texts with word shingles and Jaccard similarity in PHP

I wanted to compare passages even when only part of the text matched. Slide a window of `n` words across each passage, keep distinct windows and divide the size of the intersection by the size of the union. The result measures overlap. A score of 100% means the sets of phrases are identical, which says nothing about authorship.

For “red green blue” and “red green gold”, two of four distinct words match (50%). With pairs only “red green” matches out of three (33.33%). Longer windows reward matching word order.

```php
function shingles(array $words, int $n): array {
    if ($n < 1) throw new InvalidArgumentException('Expected a positive length');
    $set = [];
    for ($i = 0; $i + $n <= count($words); $i++) {
        $set[implode(' ', array_slice($words, $i, $n))] = true;
    }
    return $set;
}

function overlap(array $a, array $b, int $n): ?float {
    $left = shingles($a, $n);
    $right = shingles($b, $n);
    $union = $left + $right;
    if (!$union) return null;
    return 100 * count(array_intersect_key($left, $right)) / count($union);
}

$a = ['red', 'green', 'blue'];
$b = ['red', 'green', 'gold'];
echo round(overlap($a, $b, 2), 2); // 33.33
```

The original concatenated neighboring words without separators, making “ab c” and “a bc” indistinguishable. Keeping spaces fixes that. When neither passage has a full window, the score is undefined.

## Average across window lengths

My second version removed common words and averaged scores for lengths one through five. The [original stop words](stop-words.txt) are language-specific data. Removing them before building shingles makes formerly separated words adjacent. This version needs mbstring and skips lengths with no windows in either passage.

```php
function tokens(string $text, array $stop): array {
    $text = mb_strtolower($text, 'UTF-8');
    $words = preg_split('/[^\p{L}]+/u', $text, -1, PREG_SPLIT_NO_EMPTY);
    return array_values(array_diff($words, $stop));
}

$stop = file(__DIR__ . '/stop-words.txt', FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
$a = tokens($text1, $stop);
$b = tokens($text2, $stop);
$scores = [];
for ($n = 1; $n <= 5; $n++) {
    $score = overlap($a, $b, $n);
    if ($score !== null) $scores[] = $score;
}
$average = $scores ? round(array_sum($scores) / count($scores), 2) : null;
```
