# Style a Google Maps v2 marker popup with ExtInfoWindow

![Custom marker popup on the map](gmap_custom_infowindow.png)

The [ExtInfoWindow 1.2 example](http://gmaps-utility-library-dev.googlecode.com/svn/tags/extinfowindow/1.2/examples/) from the [Maps utility library](http://code.google.com/p/gmaps-utility-library-dev/) let me pass a style name, `ym`, and HTML to `marker.openExtInfoWindow`. When the content changed after opening, the popup needed `map.getExtInfoWindow().resize()` to recalculate its size.

Google retired Maps JavaScript API v2. The code preserves the original click handler and stylesheet, which also depended on a separate utility script and image assets.

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Strict//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-strict.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
  <head>
    <meta http-equiv="content-type" content="text/html; charset=utf-8" />
    <title>ExtInfoWindow Example: Simple Example</title>

    <link type="text/css" rel="Stylesheet" media="screen" href="ym.css" />

    <script
      type="text/javascript"
      src="http://maps.google.com/maps?file=api&amp;v=2&amp;key=YOUR_API_KEY"
    ></script>
    <script src="extinfowindow_packed.js" type="text/javascript"></script>
    <script type="text/javascript">
      var map
      function load() {
        if (GBrowserIsCompatible()) {
          map = new GMap2(document.getElementById('map'))
          map.setCenter(new GLatLng(44, -96), 4)
          map.addControl(new GLargeMapControl())
          map.enableScrollWheelZoom()

          var marker = new GMarker(new GLatLng(44, -96))

          GEvent.addListener(marker, 'click', function () {
            marker.openExtInfoWindow(
              map,
              'ym',
              '<div class="title">Hello</div><div id="z" class="body">I\'m some HTML content that will go in the simple<br>example\'s ExtInfoWindow.</div>',
              { beakOffset: 3 }
            )
          })

          //TODO: if content changes call map.getExtInfoWindow().resize();

          map.addOverlay(marker)
        }
      }
    </script>
  </head>
  <body onload="load()" onunload="GUnload()">
    <div id="map" style="width:400px;height:400px"></div>
  </body>
</html>
```

## ym.css

```css
#ym {
  width: 300px;
}
#ym_contents {
  background-color: #fff;
  border: 1px solid #999;
  -moz-border-radius: 3px;
  -webkit-border-radius: 3px;
  border-radius: 3px;
}

#ym_contents .title {
  background-color: #fa8a1a;
  color: #fff;
}

#ym_beak {
  width: 28px;
  height: 38px;
  background: url('beak.png') top left no-repeat transparent;
}
* html #ym_beak {
  /* Alpha transparencies hack for IE */
  background-image: none;
  filter: progid:DXImageTransform.Microsoft.AlphaImageLoader(src='beak.png', sizingMethod='crop');
}
#ym_tl,
#ym_tr,
#ym_bl,
#ym_br,
#ym_t,
#ym_l,
#ym_r,
#ym_b {
  height: 0px;
  width: 0px;
}

#ym_beak {
  z-index: 2;
}

#ym_close {
  width: 21px;
  height: 21px;
  background: url('red_close.png') top left no-repeat transparent;
  cursor: pointer;
}
* html #ym_close {
  background-image: none;
  filter: progid:DXImageTransform.Microsoft.AlphaImageLoader(src='red_close.png', sizingMethod='crop');
}
```
