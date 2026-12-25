# Detecting the first time a heading enters the viewport

On a long page I wanted to log each heading once, even if I scrolled back and forth over it. In October 2020 I tried a scroll listener per heading, a single listener that checked a list of headings, and one IntersectionObserver.

The first two approaches kept asking the same question on every scroll. Here's the vertical check from the experiment, simplified.

```js
const rect = heading.getBoundingClientRect();
if (rect.top >= 0 && rect.bottom <= window.innerHeight) {
  console.log(heading.textContent);
  // Remove this heading from subsequent checks.
}
```

A single listener still has to measure each remaining heading. And if the first heading is already on screen, a scroll listener alone won't report it until somebody scrolls.

## Let the browser tell us when to stop watching

Run this after the headings exist. This version of the demo uses one observer for every heading and drops each target as soon as it qualifies.

```js
const observer = new IntersectionObserver((entries, observer) => {
  for (const entry of entries) {
    if (!entry.isIntersecting) continue;
    console.log(entry.target.textContent);
    observer.unobserve(entry.target);
  }
});

for (const heading of document.querySelectorAll("h3")) {
  observer.observe(heading);
}
```

The browser sends an initial observation for each target, including those outside the viewport. That's why the check comes before unobserving. Calling `disconnect()` here would also stop watching headings farther down the page.

## The two checks disagree at the edge

Put a two-line heading halfway across the bottom of the viewport and reload. The observer above logs it immediately. The manual check waits for the bottom of the heading to fit.

For a heading that must fit completely, pass `{ threshold: 1 }` as the second constructor argument **and** change the guard inside the loop.

```js
if (!entry.isIntersecting || entry.intersectionRatio < 1) continue;
```

The threshold controls when the browser sends updates. The guard also handles the initial observation of a partially visible heading. This checks both axes and accounts for clipping by ancestors. A heading taller than the viewport can never qualify.

Either version measures geometry. Counting a heading as read would require a separate decision about how long it stayed on screen.
