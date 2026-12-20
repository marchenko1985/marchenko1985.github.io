# Keep 20 px gutters between three fluid Masonry columns

Three columns need two interior gaps. Subtract 40 px before dividing the container width by three. At 940 px, each column should be 300 px. My IE test sometimes wrapped to two columns after resizing, so the first example subtracts an extra tenth of a pixel for rounding.

```html
<!DOCTYPE html>
<title>Fluid (Responsive) Masonry With Static Gutters</title>
<style>
  body {
    margin: 20px; /* outer gutter */
  }

  .item {
    background: #ccc;
    margin-bottom: 20px; /* gutter between rows */
    width: calc((100% - 40.1px) / 3); /* columns with - is 1/3 of container with, minus 2 * gutter */
  }

  .item.h1 {
    height: 100px;
  }

  .item.h2 {
    height: 150px;
  }
</style>
<div id="container">
  <div class="item h2"></div>
  <div class="item h1"></div>
  <div class="item h2"></div>
  <div class="item h1"></div>
  <div class="item h2"></div>
  <div class="item h1"></div>
  <div class="item h2"></div>
  <div class="item h1"></div>
  <div class="item h2"></div>
  <div class="item h1"></div>
</div>

<script src="http://masonry.desandro.com/masonry.pkgd.min.js"></script>
<script>
  new Masonry(document.getElementById('container'), { gutter: 20 })
</script>
```

## Use an inner wrapper

Give each outer item about one third of the width. The inner wrapper reserves the right and bottom gaps. Only the top and left margins are needed on the body because the last column already carries a right gutter.

```html
<!DOCTYPE html>
<title>Fluid (Responsive) Masonry With Static Gutters</title>
<style>
  body {
    margin: 20px 0 0 20px; /* left and top outer gutter */
  }

  .item {
    width: 33.3332%; /* column width - 1/3 of container */
  }

  .gutter {
    padding-right: 20px; /* right column gutter */
    padding-bottom: 20px; /* bottom column gutter */
  }

  .content {
    background: #ccc;
  }

  .content.h1 {
    height: 100px;
  }

  .content.h2 {
    height: 150px;
  }
</style>
<div id="container">
  <div class="item">
    <div class="gutter"><div class="content h2"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h1"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h2"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h1"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h2"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h1"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h2"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h1"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h2"></div></div>
  </div>
  <div class="item">
    <div class="gutter"><div class="content h1"></div></div>
  </div>
</div>

<script src="http://masonry.desandro.com/masonry.pkgd.min.js"></script>
<script>
  new Masonry(document.getElementById('container'))
</script>
```
