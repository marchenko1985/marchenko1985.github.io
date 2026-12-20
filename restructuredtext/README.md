# Convert a reStructuredText grid table to HTML from PHP

I tried [reStructuredText](https://docutils.sourceforge.io/docs/user/rst/quickref.html) because I wanted a plain-text table with merged cells and lists. In the grid below, removing part of a vertical border joins columns. Leaving part of a horizontal border open lets a cell continue into the next row.

My PHP test posted the document as the `rst` field to a remote converter. The endpoint used plain HTTP. Treat this as a record of the request format and keep private documents local.

```php
<?php

$rst = 'Hello
=====

mac was here

* list item
* list item

lalla

+------------------------+------------+----------+----------+
| Header row, column 1   | Header 2   | Header 3 | Header 4 |
| (header rows optional) |            |          |          |
+========================+============+==========+==========+
| body row 1, column 1   | column 2   | column 3 | column 4 |
+------------------------+------------+----------+----------+
| body row 2             | Cells may span columns.          |
+------------------------+------------+---------------------+
| body row 3             | Cells may  | - Table cells       |
+------------------------+ span rows. | - contain           |
| body row 4             |            | - body elements.    |
+------------------------+------------+---------------------+
';

$url = 'http://api.rst2a.com/1.0/rst2/html';

$ch = curl_init();
curl_setopt($ch, CURLOPT_URL, $url);
curl_setopt($ch, CURLOPT_RETURNTRANSFER, 1);
curl_setopt($ch, CURLOPT_POST, true);

$data = array(
    'rst' => $rst
);

curl_setopt($ch, CURLOPT_POSTFIELDS, $data);
$output = curl_exec($ch);
$info = curl_getinfo($ch);
curl_close($ch);

if ($output !== false) echo htmlspecialchars($output, ENT_QUOTES, "UTF-8");
```

The revised example displays the returned HTML as source. I also found a Python [XHTML-to-reST experiment](http://svn.berlios.de/svnroot/repos/docutils/trunk/sandbox/xhtml2rest/xhtml2rest.py) for the reverse direction. I didn’t verify round-trip conversion or find a confirmed PHP implementation in these notes.
