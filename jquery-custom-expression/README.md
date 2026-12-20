# Select elements by computed display with a jQuery pseudo-selector

The custom `:block` filter checks computed `display`. In this jQuery 1.x example the second span disappears and the inline span stays visible. An element with `display: block` can still have a hidden ancestor, so this test says nothing about actual visibility.

```html
<!DOCTYPE html>
<title>jQuery Custom Expression</title>
<meta charset="UTF-8" />

<span>Hello</span>
<span style="display:block">World</span>

<script src="http://ajax.googleapis.com/ajax/libs/jquery/1/jquery.min.js"></script>
<script>
  ;(function ($) {
    $.extend($.expr[':'], {
      block: function (a, i, m) {
        return $(a).css('display') == 'block'
      }
    })
  })(jQuery)
</script>
<script>
  jQuery('span:block').hide()
</script>
```
