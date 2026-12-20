# Register and fill DoubleClick ad slots on a search page

The old Google Ad Manager tags split setup from placement. My home page registered a single 240×400 slot. The search page also supplied a city and search keyword before requesting ads. Both pages loaded `google_service.js` first.

![Original DoubleClick configuration](DoubleClick.png)

## Page setup

```js
var publisher = 'ca-pub-EXAMPLE'
GS_googleAddAdSenseService(publisher)
GS_googleEnableAllServices()
GA_googleAddAttr('region', 'kiev')
GA_googleAddAttr('region', 'lviv')
GA_googleAddAttr('keyword', 'example')
GA_googleAddSlot(publisher, 'Marketing_VacList_240x400')
GA_googleFetchAds()
```

This was the syntax I tried for multiple values of the same key. The home page omitted the attributes and used `Marketing_Home_240x400`. With several placements, register them all before the fetch.

## At the placement

```html
<div style="width:240px;height:400px">
  <script>GA_googleFillSlot('Marketing_VacList_240x400')</script>
</div>
```

I targeted `#google_ads_div_Marketing_VacList_240x400_ad_container` to style the generated container when an ad appeared. That ID was an implementation detail of the legacy tags. New integrations use Google Publisher Tag and shouldn’t depend on those IDs or the old targeting limits.
