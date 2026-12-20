# Drupal Locale Block

Если на главной странице отображается конкретная нода, то блок **locale** (отображающий доступные языки сайта), на главной странице не работает

Проблема лечиться в файле: `/modules/locale/locale.module`

```php
//$path = drupal_is_front_page() ? '<front>' : $_GET['q'];
$path = drupal_is_front_page() && 'node' != arg(0) ? '<front>' : $_GET['q'];
```
