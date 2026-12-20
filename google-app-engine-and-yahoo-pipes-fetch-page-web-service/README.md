# Why my App Engine page fetcher timed out in Yahoo Pipes

The Yahoo Pipes Fetch Page module had a 200 KB limit in my test. I tried moving page retrieval into a Python Google App Engine service and using the Web Service module to return an enriched feed.

![Original Yahoo Pipes Fetch Page workflow](113.png)

The old `webapp` handlers read the form field `data` as JSON and walked `items`. One handler added an `html` property. The second extracted the body and stripped script, noscript and style blocks. The pipe then received the modified JSON.

![Yahoo Pipes workflow calling the App Engine service](25.png)

The result was a failed experiment.

```text
Web service failure:
An Error Occurred
408 User-agent timeout (select)
```

The handler fetched links serially before returning anything. That made total latency depend on every page, but I didn’t isolate which request timed out. Moving the fetch changed the size constraint and left the caller’s deadline in place.

I also spotted two independent bugs in the archived Python. `read()` returned a string, so `html[0]` retained only its first character. The body extractor assumed there was always a match. Neither explains the timeout by itself. Yahoo Pipes has since closed.
