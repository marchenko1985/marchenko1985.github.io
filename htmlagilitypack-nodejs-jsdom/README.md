# Edit an HTML file in Node.js with jsdom

I wanted a Node.js equivalent of HTML Agility Pack for changing a saved page. Install `jsdom` and run the CommonJS script beside `index.html`.

```javascript
const { JSDOM } = require("jsdom")
const {readFileSync} = require('fs')

const dom = new JSDOM(readFileSync('index.html', 'utf-8'))
const document = dom.window.document

for(const s of Array.from(document.querySelectorAll('script'))) {
    console.log(s.getAttribute('src'))
}

const x = document.createElement('SCRIPT')
x.setAttribute('foo', 'bar')
x.textContent = "console.log('hello')"
document.body.appendChild(x)

console.log(dom.serialize())
```

An inline script has no `src`, so the first loop can print `null`. The new script is serialized into the HTML. jsdom leaves scripts disabled by default, but opening the output in a browser can execute them. Send diagnostics to stderr if redirecting the HTML to a file.
