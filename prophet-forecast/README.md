# Can Prophet beat yesterday’s closing price?

The folder was called `facebookprophet`, but the October 2023 code trained an LSTM on windows of 60 prices. When revisiting the experiment I tried [Prophet](https://facebook.github.io/prophet/) on the saved data. I wanted to know how much work it would take to forecast the next 20 trading sessions and whether the result beat simply repeating the last known price.

Prophet fits a trend that can change slope and adds repeating patterns. I would try it first on something like daily support ticket counts, where Mondays reliably differ from Sundays. A stock price gives it a harder test.

## Give the model dates, then ask for specific dates back

I used 578 adjusted closing prices for CFLT from June 24, 2021 through October 10, 2023. To recreate the input with `pip install yfinance`, request one extra day because the end date is exclusive. Historical adjustments can change since the original download.

```python
import yfinance as yf

prices = yf.Ticker("CFLT").history(
    start="2021-06-24", end="2023-10-11", auto_adjust=True
)
prices["Close"].rename("price").to_csv(
    "cflt.csv", index_label="date", date_format="%Y-%m-%d"
)
```

For the forecast itself, install `prophet` and `pandas`. Prophet expects a timestamp called `ds` and a numeric observation called `y`. It accepts irregular dates. I held back the last 20 rows and passed those dates alone to `predict`. Generating 20 calendar days would include weekends and end the forecast too early.

```python
import pandas as pd
from prophet import Prophet

data = pd.read_csv("cflt.csv", parse_dates=["date"])
data = data.rename(columns={"date": "ds", "price": "y"}).sort_values("ds")
train, test = data.iloc[:-20], data.iloc[-20:]

model = Prophet()
model.fit(train)
forecast = model.predict(test[["ds"]])
actual = test.y.to_numpy()
predicted = forecast.yhat.to_numpy()
last = train.y.iloc[-1]

print("Prophet MAE", abs(actual - predicted).mean())
print("Last price MAE", abs(actual - last).mean())
```

With Prophet 1.6.0, the mean absolute error over September 13 through October 10 was **$7.89 per share**. Repeating the September 12 close of $33.56 for all 20 sessions gave **$3.27**.

## Would a different cutoff change the answer?

I repeated the test across six consecutive windows. Each fit sees all the prices available at its cutoff. Neither method gets to see a new price during the next 20 sessions.

```python
scores = []
for end in range(len(data) - 120, len(data), 20):
    history = data.iloc[:end]
    window = data.iloc[end:end + 20]
    fitted = Prophet(uncertainty_samples=0).fit(history)
    estimate = fitted.predict(window[["ds"]]).yhat.to_numpy()
    observed = window.y.to_numpy()
    scores.append((abs(observed - estimate).mean(),
                   abs(observed - history.y.iloc[-1]).mean()))

print(pd.DataFrame(scores, columns=["Prophet", "Last"]).round(2))
```

| Window, oldest first | Prophet MAE ($) | Last close MAE ($) |
|---|---:|---:|
| 1 | 1.04 | 2.29 |
| 2 | 9.71 | 5.62 |
| 3 | 6.91 | 0.99 |
| 4 | 11.47 | 2.55 |
| 5 | 14.01 | 0.76 |
| 6 | 7.89 | 3.27 |

Stopping after the first window would have convinced me to keep Prophet. Across all six I would keep the simpler forecast for this series. For a weekly pattern I would run the same test against the value from the corresponding weekday in the last observed week.

One trap in my old LSTM script was `sqrt(mean(errors)**2)`. That gives the absolute average error, so equally large misses in opposite directions cancel. For RMSE use `sqrt(mean(errors**2))`. The old validation also fed actual prices back into each successive input window. That answers a one-step question, so I left those scores out of this comparison.
