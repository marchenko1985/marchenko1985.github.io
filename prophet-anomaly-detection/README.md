# Is 20 applications in an hour unusually low? Asking Prophet in 2019

If 20 people apply for jobs between 3 and 4 in the morning, I might sleep through it. If the same thing happens at 3 in the afternoon, I want to know whether the application form still works.

In 2019 I wanted to stop guessing where to put the line on a monitoring chart. Could I give a model the history of a metric, ask what range it expected for the latest reading, and raise an alert if the actual value fell outside?

There was a lot of excitement about neural networks at the time. The tool I tried here was Facebook's Prophet, a regression model that can account for trend and recurring patterns. I tried it on two signals where “unusual” meant different things.

## What the notebooks actually checked

| | Job applications | CPU utilization |
| --- | --- | --- |
| What would get my attention? | A drop or a spike | A spike |
| Prediction interval | 95% | 99% |
| Daily and weekly seasonality | Both disabled | Both enabled |
| Test | Below the lower bound or above the upper bound | Above the upper bound only |

For applications I counted desktop submissions in SQL Server. I tried 15-minute and hourly buckets. The saved series has 505 consecutive hourly timestamps spanning 21 days. Here is the hourly grouping with simplified names. I would exclude the hour still in progress, since five minutes of activity compared with a full hour can look like an outage.

```sql
DECLARE @end datetime = DATEADD(hour, DATEDIFF(hour, 0, GETDATE()), 0);

SELECT DATEADD(hour, DATEDIFF(hour, 0, submitted_at), 0) AS ds,
       COUNT(*) AS y
FROM dbo.DesktopApplications
WHERE submitted_at >= DATEADD(day, -21, @end)
  AND submitted_at < @end
GROUP BY DATEADD(hour, DATEDIFF(hour, 0, submitted_at), 0)
ORDER BY ds;
```

There is a catch in using this query for monitoring. If nobody applies for a whole hour, there is no row to check. Join against a calendar of expected hours and fill a missing count with zero only after verifying that collection is working. Otherwise the latest row might still be yesterday's perfectly healthy reading.

Both notebooks used multiplicative seasonality, disabled yearly seasonality and set `changepoint_range=0.99`. That last setting allowed potential changes in trend almost up to the end of the history. It did not set the alert threshold. In the application model all built-in seasonalities were switched off, so selecting multiplicative mode alone gave it no daily cycle to learn.

## One number for the monitor

I wrapped the application experiment in a small Flask endpoint. A caller posted an ordered JSON array of observations with `ds` for the timestamp and `y` for the count. The endpoint fitted a fresh model per request and returned the series for plotting, the interval width and a single integer for the caller to check.

This is the core of the original handler, condensed. The rows must be sorted by time because it pairs observations with predictions by position.

```python
model.fit(df)
result = model.predict(df)[["ds", "yhat", "yhat_lower", "yhat_upper"]].copy()
result["fact"] = df["y"].to_numpy()
result["anomaly"] = (
    (result.fact < result.yhat_lower) | (result.fact > result.yhat_upper)
).astype(int)

return jsonify(
    data=result.to_dict(orient="records"),
    interval_width=0.95,
    alert=int(result.anomaly.iloc[-1]),
)
```

The last saved application notebook run returned `0` for that final flag. An earlier point could be outside the band and the endpoint would still return zero if the latest point was inside. The CPU notebook set the lower edge of the chart to zero and only tested the upper bound.

The application notebook had a date split, but I had commented it out. Both notebooks let the model see the very points it was judging. That made the charts useful for looking back. They couldn't tell me how often an alert would have caught an incident as it happened.

## Replay one afternoon without showing the model the answer

I reconstructed a smaller test with invented counts and the newer `prophet` package. The old import was `fbprophet`. Here a normal office hour averages 100 applications and a quiet hour averages 20. I forced the last reading, at 15:00, down to 20.

```python
import numpy as np
import pandas as pd
from prophet import Prophet

ds = pd.date_range("2019-10-04 15:00", periods=505, freq="h")
rng = np.random.default_rng(42)
counts = rng.poisson(20 + 80 * ((ds.hour >= 9) & (ds.hour < 18)))
counts[-1] = 20
df = pd.DataFrame({"ds": ds, "y": counts})

def check(history, daily):
    np.random.seed(42)
    model = Prophet(
        daily_seasonality=daily, weekly_seasonality=False,
        yearly_seasonality=False, seasonality_mode="multiplicative",
        interval_width=0.95, changepoint_range=0.99,
    )
    model.fit(history)
    point = model.predict(df.tail(1)[["ds"]]).iloc[0]
    low, high = point.yhat_lower, point.yhat_upper
    actual = df.y.iloc[-1]
    print(round(low), round(high), actual, bool(actual < low or actual > high))

check(df, False)
check(df.iloc[:-1], False)
check(df.iloc[:-1], True)
```

With Prophet 1.6.0 I got these rounded bounds. The interval estimates use simulation and can vary across environments.

| Data available during fitting | Daily cycle | Expected range | Alert for 20 |
| --- | --- | ---: | --- |
| Including the last hour | Off | −24 to 123 | No |
| Through the previous hour | Off | −23 to 128 | No |
| Through the previous hour | On | 81 to 131 | Yes |

The negative lower bounds are a useful warning. The model was free to predict impossible counts. In the second run even zero applications would have passed the check. Holding back the last hour made the test fairer, but telling Prophet to learn the daily pattern changed the answer.

If I revisited this, I would replay one completed hour at a time and compare the alerts with known incidents and a simple baseline for the same hour of the week. The experiment saved me a more basic lesson. Before trusting an alert, try feeding it a complete outage and see whether it notices.
