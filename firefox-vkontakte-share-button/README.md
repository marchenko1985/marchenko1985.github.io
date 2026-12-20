# Sharing a page with VK from a Firefox bookmarklet

The original shortcut opened a 500 × 500 sharing window for the current page. Save this single line as the location of a bookmark. It uses the VK share endpoint and encodes the entire URL so an ampersand in the page's query string stays part of the link.

```js
javascript:void(window.open('https://vk.com/share.php?url='+encodeURIComponent(location.href),'','width=500,height=500'))
```

Only use it on public pages. Clicking it sends the URL, including its query string and fragment, to VK. The endpoint and browser restrictions can change.
