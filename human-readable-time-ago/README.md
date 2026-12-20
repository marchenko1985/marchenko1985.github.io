# Format Russian relative times in PHP, C# and JavaScript

Choose the unit before rounding. For 3,452 seconds, 57.53 minutes rounds to `58 минут назад` (58 minutes ago). Russian uses three forms. Compare 1, 2 and 5 minutes. The teens override the last digit, so 11 takes the same form as 5 while 21 follows 1.

These approximations use 4.35 weeks per month. They can display 60 minutes just below the hour. I fixed two spellings and stopped the conversion loop at decades.

## PHP for past timestamps

```php
<?php

echo ago(time() - 3452); // will return: 58 минут назад

function ago($timestamp) {
    $difference = time() - $timestamp;
    $periods = array(
        array('секунду', 'секунды', 'секунд'),
        array('минуту', 'минуты', 'минут'),
        array('час', 'часа', 'часов'),
        array('день', 'дня', 'дней'),
        array('неделю', 'недели', 'недель'),
        array('месяц', 'месяца', 'месяцев'),
        array('год', 'года', 'лет'),
        array('десятилетие', 'десятилетия', 'десятилетий'),
    );

    $lengths = array('60','60','24','7','4.35','12','10');

    for($j = 0; $j < count($lengths) && $difference >= $lengths[$j]; $j++)
        $difference /= $lengths[$j];

    $difference = round($difference);

    $cases = array (2, 0, 1, 1, 1, 2);
    $text = $periods[$j][ ($difference%100>4 && $difference%100<20)? 2: $cases[min($difference%10, 5)] ];
    return $difference.' '.$text . ' назад';
}
```

## C# for past and future times

```csharp
public static string timeAgo(DateTime date)
{
    var now = DateTime.Now;
    if (date == now) return "только что";

    double difference = Math.Abs( (now - date).TotalSeconds );

    List<string[]> periods = new List<string[]>();
    periods.Add(new string[] {"секунду", "секунды", "секунд" });
    periods.Add(new string[] {"минуту", "минуты", "минут" });
    periods.Add(new string[] {"час", "часа", "часов" });
    periods.Add(new string[] {"день", "дня", "дней" });
    periods.Add(new string[] {"неделю", "недели", "недель" });
    periods.Add(new string[] {"месяц", "месяца", "месяцев" });
    periods.Add(new string[] {"год", "года", "лет" });
    periods.Add(new string[] { "десятилетие", "десятилетия", "десятилетий" });

    double[] lengths = new double[] { 60, 60, 24, 7, 4.35, 12, 10 };
    int[] cases = new int[] { 2, 0, 1, 1, 1, 2 };

    int j = 0;
    for (j = 0; j < lengths.Length && difference >= lengths[j]; j++)
    {
        difference = difference / lengths[j];
    }

    difference = Math.Round(difference, MidpointRounding.AwayFromZero);

    string text = periods[j][ ( difference%100 > 4 && difference%100 < 20 ) ? 2 : cases[(int)Math.Min(difference%10, 5)] ];

    string prefix = date > now ? "через " : string.Empty;
    string suffix = date < now ? " назад" : string.Empty;

    return string.Format("{0}{1} {2}{3}", prefix, difference, text, suffix);
}
```

## JavaScript for past times

```js
function ago(date) {
  var difference = (new Date().getTime() - date.getTime()) / 1000
  var periods = [
    ['секунду', 'секунды', 'секунд'],
    ['минуту', 'минуты', 'минут'],
    ['час', 'часа', 'часов'],
    ['день', 'дня', 'дней'],
    ['неделю', 'недели', 'недель'],
    ['месяц', 'месяца', 'месяцев'],
    ['год', 'года', 'лет'],
    ['десятилетие', 'десятилетия', 'десятилетий']
  ]

  var lengths = [60, 60, 24, 7, 4.35, 12, 10]

  for (var i = 0; i < lengths.length && difference >= lengths[i]; i++) {
    difference = difference / lengths[i]
  }

  difference = Math.round(difference)

  var cases = [2, 0, 1, 1, 1, 2]
  var text = periods[i][difference % 100 > 4 && difference % 100 < 20 ? 2 : cases[Math.min(difference % 10, 5)]]
  return difference + ' ' + text + ' назад'
}
```
