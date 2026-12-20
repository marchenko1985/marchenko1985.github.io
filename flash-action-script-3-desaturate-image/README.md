# Desaturate a Flash movie clip with ActionScript 3

Load the image into the clip first. Each of the first three rows computes the same weighted brightness, so the output has equal red, green and blue components. The last row preserves alpha.

```actionscript
import flash.filters.ColorMatrixFilter;

var matrix:Array = [
    0.309, 0.609, 0.082, 0, 0,
    0.309, 0.609, 0.082, 0, 0,
    0.309, 0.609, 0.082, 0, 0,
    0,     0,     0,     1, 0
];
myMovieClip.filters = [new ColorMatrixFilter(matrix)];
```

This replaces the clip’s existing filter list. The original note pointed to an example at `/110/` whose target I couldn’t identify in the archive.
