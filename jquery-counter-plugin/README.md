# Estimate a growing count from elapsed time with jQuery

I wanted the effect of a registration counter that keeps moving between server updates. The input was a starting value and an approximate gain per second. This is an estimate, so label it accordingly.

My original plugin varied the timer delay and the increment. It also divided `Math.random()` by an integer maximum even though JavaScript already returns a fraction. That distorted the random distribution. For a known average rate, calculating from elapsed time is simpler.

```js
;(function ($) {
  $.fn.ruacounter = function (options) {
    var settings = $.extend({ start_val: 0, gain: 0, start_timestamp: Date.now() }, options)
    return this.each(function () {
      var element = $(this)
      clearInterval(element.data('counterTimer'))
      function tick() {
        var seconds = Math.max(0, Date.now() - settings.start_timestamp) / 1000
        element.text(Math.floor(settings.start_val + settings.gain * seconds))
      }
      tick()
      element.data('counterTimer', setInterval(tick, 800))
    })
  }
})(jQuery)

$('#cvcounter').ruacounter({ start_val: 0, gain: 0.784 })
$('#cvcounter2').ruacounter({ start_val: 10, gain: 1.784 })
```

After ten seconds the estimates are 7 and 27. A delayed timer catches up on its next tick. Clear the stored interval before removing a counter from the page.
