# Measuring the browser viewport in JavaScript

Use `window.innerWidth` and `window.innerHeight` for the viewport in CSS pixels, including any scrollbar. In standards mode, `document.documentElement.clientWidth` excludes the vertical scrollbar. Pick deliberately if a few pixels change the layout.

The 2010 compatibility fallback tried the root element and then the body for older browsers. It treated zero as missing. Read the values again on resize if the window can change size.

crossbrowser get window dimensions in javascript

```js
var windowWidth = window.innerWidth
  ? window.innerWidth
  : document.documentElement.clientWidth
  ? document.documentElement.clientWidth
  : document.body.clientWidth
var windowHeight = window.innerHeight
  ? window.innerHeight
  : document.documentElement.clientHeight
  ? document.documentElement.clientHeight
  : document.body.clientHeight
```
