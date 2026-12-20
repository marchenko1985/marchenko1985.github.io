# jQuery unwrap links

Two ways:

```js
$('a').contents().unwrap()

$('a').each(function () {
  $(this).replaceWith(this.childNodes)
})
```
