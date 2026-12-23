# Derive a full name from two RxJS streams

I wanted the equivalent of Knockout’s `ko.computed` in Angular. When either name changes, combine it with the latest value of the other. In RxJS the dependencies are explicit.

```js
import { BehaviorSubject, combineLatest, map } from 'rxjs'

const first = new BehaviorSubject('Ada')
const last = new BehaviorSubject('Byron')
const fullName = combineLatest([first, last]).pipe(
  map(([a, b]) => [a, b].filter(Boolean).join(' '))
)

const sub = fullName.subscribe(console.log) // Ada Byron
last.next('Lovelace')                       // Ada Lovelace
sub.unsubscribe()
```

My Angular form used `valueChanges` instead. Try typing only a first name into an empty form. Nothing appears because `combineLatest` waits for every source to emit once. A `BehaviorSubject` supplies its current value on subscription. For form controls, import `startWith` from RxJS and seed each stream with its control’s value.

```js
const fullName$ = combineLatest([
  firstName.valueChanges.pipe(startWith(firstName.value)),
  lastName.valueChanges.pipe(startWith(lastName.value))
]).pipe(map(([a, b]) => [a, b].filter(Boolean).join(' ')))
```

Bind `{{ fullName$ | async }}` in the template. The original demo seeded both fields with empty strings, which would hide prefilled names until the user edited them.
