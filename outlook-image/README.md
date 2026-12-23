# Can Outlook show a picture without downloading an image?

Back in 2017, opening an email often meant seeing a blank rectangle until you agreed to download pictures. I had a ridiculous question. What if I sent Outlook a table instead?

![An envelope with a red heart, rendered from 165 colored table cells](envelope.png)

That's a screenshot of a table. The envelope is 15 cells wide and 11 rows tall. Each cell has a background color. The mail client already has everything it needs to draw the picture when it receives the HTML.

[Download the standalone demo](demo.zip), unzip it and open `outlook-image.html` in a browser. Try a small logo or use the built-in envelope. Copy just the generated table into the HTML body of a test message. The JavaScript runs on the sender's side, before sending.

## One pixel, one cell

The original page loaded a local file into an image, drew it on a canvas and read the RGBA bytes. Every row starts another `tr`. Moving one pixel to the right advances four bytes, so the red channel at position (x, y) is at `4 * (y * width + x)`.

Here's the rebuilt converter. The demo draws uploaded images over white first, so transparent pixels have a predictable background. The old code passed the alpha byte straight to CSS rgba(), where numeric alpha runs from 0 to 1. That made most partially transparent pixels opaque.

```js
function pixelTable(canvas, size = 1) {
  const {width, height} = canvas
  const pixels = canvas.getContext('2d').getImageData(0, 0, width, height).data
  const table = document.createElement('table')
  table.setAttribute('role', 'presentation')
  table.cellSpacing = table.cellPadding = '0'
  table.style.borderCollapse = 'collapse'
  for (let y = 0; y < height; y++) {
    const row = table.insertRow()
    for (let x = 0; x < width; x++) {
      const i = 4 * (y * width + x)
      const cell = row.insertCell()
      cell.width = cell.height = size
      cell.bgColor = '#' + [0, 1, 2].map(k =>
        pixels[i + k].toString(16).padStart(2, '0')
      ).join('')
      cell.style.cssText = 'padding:0;font-size:0;line-height:0'
    }
  }
  return table
}
```

I originally made each cell one pixel square. The demo enlarges them so you can see the trick. To check the result, paste the table alone into an empty HTML file and open it offline. I tested that in Chromium. I have no record of which Outlook versions respected the cell sizes.

## The price of a tiny envelope

Chromium produced 17,376 bytes of HTML for those 165 cells. A 600 × 200 banner would take 120,000 cells. Even before worrying about mail clients clipping the message or adding space to empty cells, that's a spectacularly expensive way to send a picture.

I'd keep it for pixel art and put anything important in ordinary text alongside it.
