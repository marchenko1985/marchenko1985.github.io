# Store a map location in a MODX template variable

I needed editors to pick a point on a map while editing a document. I added a `map` template variable (TV) type to the old MODX manager. The field stored latitude and longitude to five decimal places, separated by `||`. The public page could reconstruct the marker from that single string.

This was a core patch for Google Maps JavaScript API v2, which has since retired. A manager update could overwrite either change.

## Add Map to the type selector

In `manager/actions/mutate_tmplvars.dynamic.php`, around line 310 in my copy, I added this option.

```php
<option value="map" <?php echo ($content['type']=='map')? "selected='selected'":""; ?>>Map</option>
```

![Map option in the template variable type selector](modx-add-new-tv-type.png)

## Capture the point

The `map` case in `manager/includes/tmplvars.inc.php` handled address lookup, dragging the marker and panning. After a pan the center became the selected point. The essential part of the generated JavaScript was the same for each interaction.

```js
function storePoint(field, point) {
  field.value = point.lat().toFixed(5) + '||' + point.lng().toFixed(5)
}

GEvent.addListener(marker, 'dragend', function () {
  var point = marker.getPoint()
  map.panTo(point)
  storePoint(field, point)
})
GEvent.addListener(map, 'moveend', function () {
  storePoint(field, map.getCenter())
})
```

Here `field` is the manager input with ID `tv` followed by the field ID. My original example initialized the map at `50.49866||30.58489`. Restore a saved point before installing the listeners so opening the form doesn’t replace an existing selection with that default.

![Manager map with address field and draggable marker](modx-add-new-tv-type2.png)

## Render the public chunk

The chunk read `[*map*]` and split it on `||`. It used `map[*id*]` for the container and `[*pagetitle*]` as the popup message. This excerpt assumes the template passed both values as serialized strings and the map was initialized. Treat the title as text when building the popup.

```js
function showPoint(map, coordinates, title) {
  var parts = coordinates.split('||')
  if (parts.length !== 2 || !parts[0].trim() || !parts[1].trim()) return
  var lat = Number(parts[0]), lng = Number(parts[1])
  if (!(Math.abs(lat) <= 90 && Math.abs(lng) <= 180)) return
  var point = new GLatLng(lat, lng)
  var marker = new GMarker(point)
  map.setCenter(point, 13)
  map.addOverlay(marker)
  GEvent.addListener(marker, 'click', function () {
    var message = document.createElement('div')
    message.appendChild(document.createTextNode(title))
    map.openInfoWindow(point, message)
  })
}
```

![Public page with a marker at the selected coordinates](modx-add-new-tv-type3.png)
