# Transparent PNG backgrounds in Internet Explorer 6

This legacy CSS used the normal background in other browsers and the proprietary `AlphaImageLoader` filter in IE6. The leading hyphens were a browser parsing trick. The filter scales the image to the element's bounds, so it can distort the image. For current browsers keep just the first declaration.

```css
background: transparent url(../img/girl1.png) no-repeat 0 0;
-background: none;
-filter: progid:DXImageTransform.Microsoft.AlphaImageLoader(src='/Theme/img/girl1.png', sizingMethod='scale');
```
