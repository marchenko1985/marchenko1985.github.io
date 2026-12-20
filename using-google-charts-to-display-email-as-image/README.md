# Render text as a PNG with the retired Google Image Charts API

I used the `d_text_outline` chart type to display an email address as an image. This was the shape of the request, with a fictional address.

```text
https://chart.apis.google.com/chart?chst=d_text_outline&chld=000000|14|h|FFFFFF|_|alex%40example.org
```

The pipe-separated options selected black text, a size of 14, horizontal orientation, a white background and the text. The address remained readable in the URL and was sent to a third party. This didn’t hide it from anyone inspecting the page.

The image endpoint has retired. [Original discussion of rendering text to PNG](https://stackoverflow.com/questions/2431345/text-to-a-png-on-app-engine-python)
