# Preserving code samples in WordPress before highlighting them

The problem I hit with TinyMCE was that the editor rewrote pasted source code before the browser ever saw it. Syntax highlighting could only color what survived that round trip.

In the classic editor I switched to HTML mode, escaped the source as text and wrapped it in `pre` and `code`. In the block editor, use a Code block. Check the published text after saving, especially angle brackets and ampersands.

```html
<pre><code class="language-html">&lt;p&gt;Hello&lt;/p&gt;</code></pre>
```

The browser displays `<p>Hello</p>` literally. For coloring, load a [Highlight.js](https://highlightjs.org/) browser bundle and a matching stylesheet. The old example used `highlight.pack.js` and `hljs.initHighlightingOnLoad()`. With version 11, initialize it after loading the library.

```js
hljs.highlightAll()
```

![Code highlighted in the original WordPress experiment](highlight_screen.png)
