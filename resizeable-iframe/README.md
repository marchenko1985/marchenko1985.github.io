# Resize a cross-origin iframe when its content changes

The parent cannot read the child document across origins. My [child page](child.txt) measured its body and sent a height to the [parent page](parent.txt), which resized `RUAFRAME`. The old [compatibility layer](http://www.onlineaspect.com/2010/01/15/backwards-compatible-postmessage/) used the URL fragment to pass the parent URL. The example only needed one direction. Native `postMessage` works in both.

For a modern version, observe a wrapper that fits the content independently of the viewport. Remove body margins or include them in the measurement.

```js
const content = document.querySelector('#content')
new ResizeObserver(() => {
  parent.postMessage({ height: content.scrollHeight }, 'https://parent.example')
}).observe(content)
```

Install the listener on the parent before loading the child. Verify both the sender and its origin.

```js
const frame = document.querySelector('#RUAFRAME')
window.addEventListener('message', event => {
  if (event.origin !== 'https://child.example' || event.source !== frame.contentWindow) return
  const height = event.data?.height
  if (Number.isInteger(height) && height > 0 && height <= 20000) {
    frame.style.height = height + 'px'
  }
})
```

The height limit is an example. Test shrinking as well as growing. Measuring a body with a viewport-sized minimum height can keep the frame from shrinking.
