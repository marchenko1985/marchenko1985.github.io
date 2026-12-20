# Choose the Russian noun form after an integer in PHP

For “comment”, 1 takes `комментарий`, 2–4 take `комментария` and 5 takes `комментариев`. Check the last two digits first because 11–14 override the last digit. Compare 11 with 21 and 12 with 22.

```php
function plural_form(int $number, array $forms): string {
    $lastTwo = abs($number % 100);
    $last = $lastTwo % 10;
    if ($lastTwo >= 11 && $lastTwo <= 14) {
        $index = 2;
    } elseif ($last === 1) {
        $index = 0;
    } elseif ($last >= 2 && $last <= 4) {
        $index = 1;
    } else {
        $index = 2;
    }
    return $number . ' ' . $forms[$index];
}

$forms = ['комментарий', 'комментария', 'комментариев'];
foreach ([0, 1, 2, 5, 7, 11, 12, 14, 21, 22, 25] as $n) {
    echo plural_form($n, $forms), PHP_EOL;
}
```

This helper covers integer counts with those three forms. Fractions need a different rule.
