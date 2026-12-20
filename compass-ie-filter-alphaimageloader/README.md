# Interpolate a PNG path in the old IE AlphaImageLoader filter

Compass read the local image dimensions at compile time. The browser needed a URL, and the Microsoft filter needed the filename interpolated inside its quoted `src` string. The prefixed declarations were an old IE workaround for transparent PNGs.

```scss
@mixin logo($png) {
  width: image-width('logos/' + $png + '.png');
  height: image-height('logos/' + $png + '.png');
  background: transparent url('http://rabota.ua/Theme/img/logos/' + $png + '.png') no-repeat 0 0;
  -background: none;
  -filter: progid:DXImageTransform.Microsoft.AlphaImageLoader(src='http://rabota.ua/Theme/img/logos/#{$png}.png', sizingMethod='scale');
  /*filter: progid:DXImageTransform.Microsoft.Gradient(GradientType=0, startColorstr='#{$png}', endColorstr='#{$png}');*/
}

.logo {
  @include logo('finance_rabota_ua');
}
```

The archived output was for `finance_rabota_ua.png`. I’ve aligned the example call with that filename and omitted unrelated inline-block rules.

```css
.logo {
  width: 328px;
  height: 34px;
  background: transparent url('http://rabota.ua/Theme/img/logos/finance_rabota_ua.png') no-repeat 0 0;
  -background: none;
  -filter: progid:DXImageTransform.Microsoft.AlphaImageLoader(src='http://rabota.ua/Theme/img/logos/finance_rabota_ua.png', sizingMethod='scale');
  /*filter: progid:DXImageTransform.Microsoft.Gradient(GradientType=0, startColorstr='finance_rabota_ua', endColorstr='finance_rabota_ua');*/
}
```
