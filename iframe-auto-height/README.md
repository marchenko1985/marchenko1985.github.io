# Resize a cross-origin iframe when its content changes

The parent can’t read the layout of a document from another origin. I had the child measure its content and send the height to the parent. In 2011 I used [Ben Alman’s jQuery postMessage plugin](http://benalman.com/projects/jquery-postmessage-plugin/), polling `outerHeight(true)` and passing the parent URL in the fragment.

This version uses a fixed parent origin and a `ResizeObserver`. Measure a content wrapper so a tall iframe can shrink again. Avoid sizing the wrapper relative to the viewport.

## Parent at https://parent.example

```html
<iframe id="details" title="Details" style="width:100%;border:0"></iframe>
<script>
  const frame = document.getElementById('details')
  window.addEventListener('message', event => {
    if (event.origin !== 'https://child.example' || event.source !== frame.contentWindow) return
    const height = event.data?.height
    if (event.data?.type === 'resize' && Number.isFinite(height) && height >= 0) {
      frame.style.height = Math.ceil(height) + 'px'
    }
  })
  frame.src = 'https://child.example/frame.html'
</script>
```

## Child at https://child.example/frame.html

```html
<style>body { margin: 0 } main { display: flow-root }</style>
<main id="content">Content can grow or shrink here.</main>
<script>
  const content = document.getElementById('content')
  new ResizeObserver(() => {
    const height = content.getBoundingClientRect().height
    parent.postMessage({ type: 'resize', height }, 'https://parent.example')
  }).observe(content)
</script>
```

Register the listener before loading the frame so the first measurement isn’t lost. Both pages need to cooperate.
