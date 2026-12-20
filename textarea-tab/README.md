# Insert a tab at the caret in a textarea

For a code editor, a literal tab can be more useful than moving focus. Make this behavior optional and keep Shift+Tab available to leave the editor. In an ordinary form, leave Tab alone.

```html
<label><input id="indent" type="checkbox"> Insert tabs (Shift+Tab leaves the editor)</label>
<textarea id="data" rows="20" cols="35" wrap="off" aria-label="Code"></textarea>
<script>
  const editor = document.getElementById('data')
  editor.addEventListener('keydown', event => {
    if (!document.getElementById('indent').checked || event.key !== 'Tab' ||
        event.shiftKey || event.altKey || event.ctrlKey || event.metaKey) return

    event.preventDefault()
    const start = editor.selectionStart
    const end = editor.selectionEnd
    editor.setRangeText('\t', start, end, start === end ? 'end' : 'select')
  })
</script>
```

The 2010 version spliced the value by hand and used `document.selection` in Internet Explorer. `setRangeText` preserves the two cases I cared about. With a caret, typing continues after the tab. With a selection, the tab replaces the selected text and stays selected.
