# Derive searchable location fields from a map pin

I wanted someone to enter an address or drag a marker once. A listing should then be searchable by city, official district, informal neighborhood or distance to the nearest metro station. Two queries motivated the experiment, “within 1,000 metres of a station” and “in Troieshchyna”, a neighborhood whose name might be missing from the postal address.

![Map helper with a marker, address fields and nearby metro stations](map-helper.png)

## What each service supplied

- **Yandex Maps** handled address search, marker drag events, reverse geocoding and a separate metro lookup. I calculated a distance from the pin to each returned station.
- **Google Geocoder** supplemented the administrative address. The merge started with Google’s country, city and street, then let Yandex replace fields it supplied. The street could also include a building number.
- **Wikimapia** supplied named areas inside a bounding box. The PHP helper cached candidate places by box, then tested the selected point against each polygon. That last test mattered because two points in the same box can belong to different neighborhoods.

The prototype excluded names that duplicated the country, city or district. A box query had a 100-result limit, so absence from the result didn’t establish that an area had no name.

## Keep the map independent of the form

The map holder emitted a jQuery `change` event with the combined record. A listener could update the fields or evaluate a distance limit without knowing which service supplied the data.

```js
YMaps.jQuery(map_holder_selector).bind('change', function (event, data) {
  var nearMetro = data.MetroStations.some(function (station) {
    return Number.isFinite(station.Distance) && station.Distance <= 1000
  })
  // Use nearMetro and data.MicroDistincts in the listing form.
})
```

The original payload spelled longitude `Longtitude`, district `Distinct` and neighborhoods `MicroDistincts`. Those names matter when reading older code. The example above assumes numeric distances in metres.

## What I would check before relying on the results

The old distance helper passed latitude first to `YMaps.GeoPoint` even though that constructor takes longitude first. Recheck saved distances before using a cutoff. A straight-line distance also says nothing about the walking route. A failed station lookup should be recorded separately from a successful lookup with no nearby stations.

The service APIs were from 2011. The Drupal integration and contributing coordinates back to Google Places, Yandex and Wikimapia were ideas for later work. I didn’t record completing them.
