# Showing a word-level diff in JavaScript

[John Resig's diff algorithm](https://johnresig.com/projects/javascript-diff-algorithm/) returns HTML with insertions and deletions marked up. Extract [the archived example](jsdiff.zip) and place `jsdiff.js` beside this page.

```html
<!doctype html>
<meta charset="utf-8">
<div id="res"></div>
<script src="jsdiff.js"></script>
<script>
  document.getElementById('res').innerHTML = diffString(
    'The red brown\nfox jumped over the rolling log.',
    'The brown spotted fox leaped over the rolling log'
  )
</script>
```

Look for the deleted word “red” and the added word “spotted”. This demo uses two fixed strings. If either input comes from a user, verify escaping before inserting the result as HTML.
