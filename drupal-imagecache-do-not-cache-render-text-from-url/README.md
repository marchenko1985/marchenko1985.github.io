# Why Drupal ImageCache reused the wrong text overlay

I wanted a single source image to show different captions for `?t=hello` and `?t=world`. Both requests used the same preset and source path, so both mapped to the same derivative file. Once it existed, Apache served it without invoking Drupal.

My Drupal 6 experiment routed ImageCache requests through Drupal before the existing-file check and removed the derivative before rendering. The **Add Text** action read `t` with a fallback of `No text`. This changed the caption on each request, but two simultaneous requests could overwrite one another and every hit paid the rendering cost.

A better cache key includes the preset, source version and normalized caption. Limit the available captions or use an uncached response for arbitrary text. Keep captions as data and avoid deleting files based on request paths.

I also tried `imagecache_external` version 1. A question mark belonging to the embedded source URL had to be encoded as `%3F` so it wouldn’t start the outer query. Only use approved image sources.
