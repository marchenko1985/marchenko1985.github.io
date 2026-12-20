# Show and hide a CSS dialog with the URL fragment

The `:target` selector applies to the element whose ID matches the URL fragment. Opening the example with `#title` changes the text from red to green.

```html
<!DOCTYPE html>
<title>Target Example</title>
<style>
  h1 {
    color: red;
  }
  h1:target {
    color: green;
  }
</style>

<h1 id="title">Hello World</h1>
```

A link to `#example` can therefore reveal a hidden panel. Changing the fragment again hides it. Back and Forward replay those changes and the browser may scroll to the target.

```html
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no" />
    <meta charset="UTF-8" />
    <title>CSS Only Dialog</title>

    <style>
      body {
        margin: auto;
        max-width: 50em;
        padding: 1em;
      }

      .dialog {
        position: fixed;
        top: 0;
        bottom: 0;
        left: 0;
        right: 0;
        background: rgba(0, 0, 0, 0.5);

        display: none;
      }

      .dialog:target {
        display: block;
      }

      .dialog .container {
        background: white;
        box-sizing: border-box;
        max-width: 90%;
        min-width: 260px;
        padding: 30px;

        position: absolute;

        left: 50%;
        top: 50%;

        -webkit-transform: translatex(-50%) translatey(-50%);
        transform: translatex(-50%) translatey(-50%);
      }

      .dialog a[href='#x'] {
        position: absolute;
        right: 10px;
        top: 10px;

        text-align: center;
        width: 50px;
        font: normal 50px/1 monospace;
        color: #999;
        text-decoration: none;
      }

      .dialog a[href='#ok'] {
        text-decoration: none;
        background: #a700ae;
        color: white;
        display: inline-block;
        padding: 0.5em 1em;
      }
    </style>
  </head>
  <body>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <a href="#example">Show Dialog</a>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>
    <p>hello</p>

    <div id="example" class="dialog">
      <div class="container">
        <a href="#x">&times;</a>
        <p>Hello World</p>
        <a href="#ok" class="btn">OK</a>
      </div>
    </div>
  </body>
</html>
```

This 2014 trick did not work in IE8. It only changes visibility. For a modal dialog, handle keyboard dismissal, focus placement and restoration, and prevent interaction with the background. Native `dialog.showModal()` provides much of that behavior.
