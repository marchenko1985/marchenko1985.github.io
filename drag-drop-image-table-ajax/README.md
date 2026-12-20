# Drop an image onto a product row and preview it before upload

A single table listener can handle every product. The drop target may be a child of a cell, so walk up to the closest `tr[data-id]`. My [original browser demo](https://jsfiddle.net/mac2000/q5jxLumq/1/) used `FileReader.readAsDataURL` for the preview. The AJAX code was commented out. Seeing an image in the table did not mean the server had saved it.

This reduced handler assumes one preview image per row. It ignores non-image files and drops outside product rows.

```js
const table = document.querySelector('table')
table.addEventListener('dragover', event => event.preventDefault())
table.addEventListener('drop', event => {
  event.preventDefault()
  const row = event.target.closest('tr[data-id]')
  const image = Array.from(event.dataTransfer.files).find(f => f.type.startsWith('image/'))
  if (!row || !image) return
  const preview = row.querySelector('img')
  if (!preview) return
  const reader = new FileReader()
  reader.onload = () => { preview.src = reader.result }
  reader.readAsDataURL(image)
})
```

For the [FormData upload](../../05/ajax-file-upload/README.md) use `id` for the row and `image` for the file. My ASP.NET handler used ImageResizer to crop a 150 × 150 thumbnail under a generated filename. Check product permissions, decoded dimensions and file type on the server, then replace the preview with the stored URL after confirmation.
