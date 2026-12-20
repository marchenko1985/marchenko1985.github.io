# Decode a Windows-1251 HTTP response in Node.js

The page was encoded as Windows-1251. Decoding the response as UTF-8 first lost characters. The original used iconv on a concatenated Buffer. A Node.js build with full ICU support also has a native decoder.

```javascript
import { writeFile } from 'node:fs/promises'

const response = await fetch('https://example.org/legacy')
if (!response.ok) throw Error(String(response.status))
const bytes = await response.arrayBuffer()
const html = new TextDecoder('windows-1251').decode(bytes)
await writeFile('list.html', html, 'utf8')
```

Run as an ES module with fetch support. Confirm the source charset first. If the saved page declares Windows-1251 in a meta tag, update that declaration to UTF-8 as well.
