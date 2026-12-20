# Switch a Drupal Views price sort from the URL

I used the second path segment of `/services/pfa` to choose a price field and direction. The view must accept that extra segment and already include the two price fields. Only the four known tokens select a sort expression.

This example uses the old Views query structure in Drupal 6. Match `Services` to the view’s machine name. The hook changes the first sort criterion and leaves any secondary ordering intact.

```php
function sync_company_prices_views_query_alter(&$view, &$query) {
    if($view->name == 'Services') {
        if (arg(1) == 'pfa') $query->orderby[0]='field_price_from_value ASC';
        if (arg(1) == 'pfd') $query->orderby[0]='field_price_from_value DESC';
        if (arg(1) == 'pta') $query->orderby[0]='field_price_to_value ASC';
        if (arg(1) == 'ptd') $query->orderby[0]='field_price_to_value DESC';
    }
}
```

## Links in the theme

```
<a href="/services/pfa">Minimum price ASC</a> |
<a href="/services/pfd">Minimum price DESC</a> |
<a href="/services/pta">Maximum price ASC</a> |
<a href="/services/ptd">Maximum price DESC</a>
```
