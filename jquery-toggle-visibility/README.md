# Toggle CSS visibility without collapsing a jQuery selection

`$('.hint').toggleVisibility(false)` hides the hints while reserving their space. Pass `true` to reveal them or omit the argument to invert each element independently. Returning `this.each(...)` preserves chaining. This two-state helper treats `collapse` like `visible`.

```js
;(function ($) {
  $.fn.toggleVisibility = function (state) {
    var bool = typeof state === 'boolean'

    return this.each(function () {
      var isHidden = $(this).css('visibility') === 'hidden'

      if (bool ? state : isHidden) {
        jQuery(this).css('visibility', 'visible')
      } else {
        jQuery(this).css('visibility', 'hidden')
      }
    })
  }
})(jQuery)
```
