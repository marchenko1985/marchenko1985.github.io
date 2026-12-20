# Fetch daily Yahoo Finance prices in Google Sheets

When GOOGLEFINANCE missed historical data I used a custom function in a bound Apps Script. Open Extensions → Apps Script, save the function and call it with `=YAHOOFINANCE("MSFT",DATE(2023,1,1),DATE(2023,2,1))`. No web app deployment is needed.

```javascript
function YAHOOFINANCE(ticker, start, end) {
  const first = Math.floor(start.getTime() / 1000)
  const last = Math.floor(end.getTime() / 1000)
  if (!(first < last)) throw Error('Expected two dates in ascending order')
  const url = 'https://query1.finance.yahoo.com/v8/finance/chart/' +
    encodeURIComponent(ticker) + '?period1=' + first + '&period2=' + last + '&interval=1d'
  const cache = CacheService.getDocumentCache()
  let text = cache.get(url)
  if (!text) {
    text = UrlFetchApp.fetch(url).getContentText()
    if (text.length < 90000) cache.put(url, text, 300)
  }
  const chart = JSON.parse(text).chart
  if (chart.error) throw Error(chart.error.description)
  const data = chart.result[0]
  const q = data.indicators.quote[0]
  const rows = [['Date', 'Open', 'High', 'Low', 'Close', 'Volume']]
  for (const [i, time] of (data.timestamp || []).entries()) {
    rows.push([new Date(time * 1000), q.open[i], q.high[i], q.low[i], q.close[i], q.volume[i]])
  }
  return rows
}
```

The original labels started with Close while the values started with Open. The order above matches the returned arrays. Close is the quoted closing price. Adjusted close is a separate series. Treat the end as exclusive and check exchange and spreadsheet time zones near day boundaries.

This unofficial endpoint can change or throttle requests. The five-minute cache reduces repeat fetches but does not schedule recalculation. Verify a sample date independently.

![Historical spreadsheet comparison before correcting the header row](demo.png)
