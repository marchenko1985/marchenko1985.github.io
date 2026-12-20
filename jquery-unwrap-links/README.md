# Remove anchor elements while keeping their contents in jQuery

Select the children before calling `unwrap()` because it removes their parent. `contents()` includes text nodes, so a plain text link keeps its label.

```js
$('a').contents().unwrap()
```

An empty anchor has no children and survives that version. To remove empty anchors too, replace each anchor with its contents.

```js
$('a').each(function () {
  $(this).replaceWith($(this).contents())
})
```

Scope the selector to the part of the document you want to change. Both versions remove the link’s attributes along with the anchor.
