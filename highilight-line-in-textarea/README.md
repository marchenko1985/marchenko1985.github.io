# Highlight the current line in a textarea

Count newlines before the caret, multiply by the line height and subtract `scrollTop`. This gives the vertical position of a one-line background stripe. Turn off wrapping and padding so each logical line occupies exactly one row.

```html
<style>
  #data {
    padding: 0;
    font: 14px/16px monospace;
    background: linear-gradient(#fff2b3, #fff2b3) no-repeat 0 0 / 100% 16px;
  }
</style>
<textarea id="data" rows="3" cols="50" wrap="off" aria-label="Text">First
Second
Third
Fourth</textarea>
<script>
  const area = document.getElementById('data')
  function highlight() {
    const caret = area.selectionDirection === 'backward'
      ? area.selectionStart : area.selectionEnd
    const row = area.value.slice(0, caret).split('\n').length - 1
    const top = row * parseFloat(getComputedStyle(area).lineHeight) - area.scrollTop
    area.style.backgroundPosition = '0 ' + top + 'px'
  }
  for (const event of ['input', 'keyup', 'mouseup', 'scroll', 'selectionchange']) {
    area.addEventListener(event, highlight)
  }
  highlight()
</script>
```

The original used jQuery 1.4.2, the jCaret plugin and a repeated `z.png`. The plugin and image were missing from the archive. This version reads the selection directly and draws the stripe with CSS. Both the offsets and the text come from the textarea, so no browser-specific newline adjustment is needed.
