# Restart an RxJS inactivity timer on user input

My Angular demo merged four browser events into one stream. Each event cancels the previous countdown through `switchMap`. Here’s the RxJS 7 version for one notification per idle period.

```js
import { fromEvent, merge, startWith, switchMap, timer } from 'rxjs'

const activity = merge(
  fromEvent(document, 'keyup'),
  fromEvent(document, 'click'),
  fromEvent(document, 'mousemove'),
  fromEvent(document, 'scroll')
)

const sub = activity.pipe(
  startWith(null),
  switchMap(() => timer(5000))
).subscribe(() => console.log('Idle'))
```

Click at second four. The notification due at second five is cancelled. You get one at second nine, then silence until the next interaction. Call `sub.unsubscribe()` when the view closes to remove the listeners and cancel any pending timer.

The 2017 version used `throttleTime(1000)` followed by `switchMap(() => interval(5000))`. It waited for the first interaction, then fired **every** five seconds while idle. Throttling could also ignore the last mouse movement in a burst. I dropped it here so the last event starts the countdown. Keep `startWith(null)` if a page left untouched should count as idle too.
