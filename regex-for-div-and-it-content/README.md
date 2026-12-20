# Replacing a div with one nested div in C#, PHP and JavaScript

This was a test of three regex engines on the same small fixture. Replace the middle `div.s`, including its nested “world” div, while leaving both siblings untouched. A lazy match through the first closing tag leaves the outer closing tag behind.

The expressions below recognize one nested level for this exact layout. They are fragile with deeper nesting, quoted attributes and class lists. For a real browser document, use `document.querySelector('div.s')?.replaceWith('XXXX')`. That also avoids rebuilding the entire body and losing event listeners.

![Original nested div replacement result](image03.png)

## C#

```csharp
string html = @"<div class=""ddd"">ddd</div>

<div class=""s"">hello<div>world</div>
</div>
<div class=""ddd"">ddd</div>";

MessageBox.Show(Regex.Replace(html, @"<div class=""s""[^>]*>((?:(?:(?!<div[^>]*>|</div>).)+|<div[^>]*>([\s\S]*?)</div>)*)</div>", "XXXXXX", RegexOptions.IgnoreCase | RegexOptions.Singleline));
```

## PHP

```php
<?php
$cnt = '<div class="ddd">hello</div>

<div class="s">hello<div>world</div>
</div>
<div class="ddd">hello</div>';

$cnt = preg_replace('#<div\s+class="s"[^>]*>((?:(?:(?!<div[^>]*>|</div>).)+|<div[^>]*>[\s\S]*?</div>)*)</div>#six', '<h1>MAC WAS HERE</h1>', $cnt);

echo $cnt;
```

## JavaScript

```html
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<title>Untitled Document</title>
<script type="text/javascript">
    function hello() {
        var cnt = document.body.innerHTML+'';
        cnt = cnt.replace(new RegExp('[\r\n]', 'gi'), '');
        cnt = cnt.replace(new RegExp('<div class="s">((?:(?:(?!<div[^>]*>|</div>).)+|<div[^>]*>.*?</div>)*)</div>', 'i'), '<h1>XXXX</h1>');
        document.body.innerHTML = cnt;
    }
</script>
</head>
<body onload="hello()">
    <div class="ddd">hello</div>

    <div class="s">hello<div>world</div>
    </div>
    <div class="ddd">hello</div>
</body>
</html>
```
