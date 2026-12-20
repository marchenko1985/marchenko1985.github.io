# Put content before both sidebars in the HTML with CSS floats

I wanted the main content first in the document while the left sidebar still appeared first visually. Source order matters for reading and keyboard navigation. It doesn’t guarantee that the browser paints the content sooner.

![Main content between the floated sidebars](129.png)

The [fixed-width example](fixed.html.txt) uses a negative right margin. In this Compass version the wrapper is 960 px, so the center is 960 − 240 − 160 = 560 px. Its left margin reserves 240 px and its right margin cancels the full 800 px occupied so far. The next float can start at the left edge.

```scss
@import 'compass';

$_WRAPPER: 960px;
$_LEFT: 240px;
$_RIGHT: 160px;

.wrapper {
  width: $_WRAPPER;
  margin: 0 auto;
  @include clearfix;
}

.left {
  @include float-left;
  width: $_LEFT;
}

.right {
  @include float-right;
  width: $_RIGHT;
}

.content-both-sidebars {
  @include float-left;
  width: $_WRAPPER - $_LEFT - $_RIGHT;
  margin: 0 -1 * ($_WRAPPER - $_RIGHT) 0 $_LEFT;
}

.content-left-sidebar {
  @include float-left;
  width: $_WRAPPER - $_LEFT;
  margin: 0 -1 * $_WRAPPER 0 $_LEFT;
}
```

My [liquid layout draft](fluid-draft.html.txt) still hardcodes `-960px` for the left column. With a full-width floated content wrapper, `margin-left: -100%` expresses that offset relative to the containing block. The inner content still needs space for the fixed sidebars.

I found the technique in [CSS negative margins algebra](http://www.severnsolutions.co.uk/twblog/archive/2004/07/01/cssnegativemarginsalgebra) and [Drupal Zen](https://www.drupal.org/project/zen).
