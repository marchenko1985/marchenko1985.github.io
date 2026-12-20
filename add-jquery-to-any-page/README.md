# Loading jQuery on demand without taking over the page’s dollar sign

I used a bookmarklet to try selectors on a page that might already use `$` for another library. The important part was waiting for the script to load before calling jQuery.

Here is the same idea as a readable browser console snippet for a page you control. The 2010 bookmarklet used a floating HTTP URL and an IE-specific `readystatechange` handler. This version pins the script and keeps its alias local.

```js
(() => {
  function run($jq) {
    console.log('jQuery', $jq.fn.jquery, 'paragraphs', $jq('p').length)
    // Original demo: $jq('p').hide()
  }

  if (window.jQuery) return run(window.jQuery)

  const script = document.createElement('script')
  script.src = 'https://code.jquery.com/jquery-3.7.1.min.js'
  script.onload = () => {
    script.remove()
    run(window.jQuery.noConflict(true))
  }
  script.onerror = () => {
    script.remove()
    console.error('Could not load jQuery')
  }
  document.head.appendChild(script)
})()
```

Calling `noConflict(true)` on a newly loaded copy restores both previous globals. Calling it on the page's own copy could break the application. If the page blocks external scripts through Content Security Policy, the load can fail.
