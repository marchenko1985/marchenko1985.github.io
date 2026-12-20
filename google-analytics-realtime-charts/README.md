# Capture Universal Analytics real-time charts for alert emails

Our alert job needed a picture of the minutes and seconds leading up to a problem. Once a minute a scheduled CasperJS script opened the Real-Time Overview in PhantomJS, waited for chart data and captured two elements.

```js
this.captureSelector('minute.png', '#ID-minuteChart')
this.captureSelector('second.png', '#ID-secondChart')
```

![Minute and second charts used in the alert](anal.png)

The mailer reused the latest images. A failed browser session could leave stale files, so include the capture timestamp when attaching them. The selectors and headless WebKit login flow belonged to the retired Universal Analytics interface. I omitted the login script. For just the number, see [the active visitor query](../../../2014/09/google-analytics-realtime-data/README.md).
