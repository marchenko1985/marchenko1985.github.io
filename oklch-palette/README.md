# Deriving a CSS palette from one OKLCH color

I wanted to move a hue slider and watch the button, the tint behind it and the text change together. The useful CSS trick is to borrow just the hue from one color while choosing the lightness and chroma of each surface independently.

![A palette with lightness, chroma and hue sliders and contrast ratios for the button](palette.png)

[Save this example as palette.html](palette.html.txt) and open it in a browser with relative color support. It runs locally. Move the lightness slider down until the button label switches to white, then hover over it. The hover color can need a different label color.

## Borrow one channel

```css
:root {
  --accent: oklch(70% .14 265);
  --paper: oklch(from var(--accent) 97% .015 h);
  --ink: oklch(from var(--accent) 22% .04 h);
  --wash: color-mix(in oklch, var(--accent) 18%, var(--paper));
  --hover: oklch(from var(--accent) calc(l * 1.1) c h);
  accent-color: var(--accent);
}
```

In `oklch(L C H)`, L controls perceived lightness, C controls how colorful the result is and H is the angle around the hue wheel. In the relative form, `l`, `c` and `h` refer to the source channels.

I gave the page and ink a small amount of chroma. They follow the accent hue without becoming as saturated as the button. The wash mixes two colors. The hover rule keeps chroma and hue, multiplying lightness by 1.1. At 70% that gives 77%.

The slider handler only needs one write for the palette itself.

```js
document.documentElement.style.setProperty(
  '--accent', `oklch(${lightness}% ${chroma} ${hue})`
)
```

## A hue strip without a list of stops

The original strip spelled out a color every 60 degrees. In a browser that supports hue interpolation, ask for the longer route between two almost identical hues. Otherwise a gradient from red back to red can look like a solid bar.

```css
.hue {
  background: linear-gradient(to right in oklch longer hue,
    oklch(72% .14 0), oklch(72% .14 1));
}
```

That example runs almost a full turn in the decreasing direction. Swap the endpoints for increasing hue. A slider that has to match the hue exactly can use explicit stops.

## Picking black or white

My first attempt used a threshold on OKLCH lightness. That missed two details. Contrast depends on relative luminance, and some high-chroma colors fall outside sRGB.

The example paints each opaque swatch into an sRGB canvas, reads one pixel and converts each normalized channel to linear light. From there the two contrast ratios are small enough to keep here.

```js
const linear = v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4
const y = .2126 * linear(r) + .7152 * linear(g) + .0722 * linear(b)
const black = (y + .05) / .05
const white = 1.05 / (y + .05)
const ink = black >= white ? 'black' : 'white'
```

Here `r`, `g` and `b` are bytes divided by 255. The initial button measured 7.74 to 1 against black in Chromium. This estimates contrast in sRGB. For a transparent surface, composite it over the actual background first.
