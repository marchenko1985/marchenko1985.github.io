# Upload an image with FormData and recover the button after failure

I used a regular file input and an XMLHttpRequest to send the image to PHP without navigating away. The `FormData` field name must match `$_FILES['file']`. Leave the multipart boundary to the browser.

```html
<form>
  <input type="file" accept="image/*" required>
  <button>Upload</button>
  <output></output>
</form>
<script>
const form = document.querySelector('form')
const input = form.querySelector('input')
const button = form.querySelector('button')
const status = form.querySelector('output')
form.addEventListener('submit', event => {
  event.preventDefault()
  const file = input.files[0]
  if (!file) return
  const data = new FormData()
  data.append('file', file)
  const xhr = new XMLHttpRequest()
  xhr.open('POST', 'handler.php')
  xhr.timeout = 30000
  input.disabled = button.disabled = true
  status.value = 'Uploading…'
  xhr.onloadend = () => {
    input.disabled = button.disabled = false
    status.value = xhr.status === 200 && xhr.responseText.trim() === 'OK'
      ? 'Uploaded' : 'Upload failed'
  }
  xhr.send(data)
})
</script>
```

The old handler trusted the browser’s MIME type and original filename. Check authorization, upload errors, size and decoded image content on the server. Assign a new name outside the executable web root. Return `OK` only after storage succeeds. [Original walkthrough](https://blog.teamtreehouse.com/uploading-files-ajax).
