# Printing an HTML node tree with PHP DOMDocument

I wanted to see the hierarchy of a page without printing the text of every element. The original version fetched Google's home page. This fixed input shows which node owns each ID and class, and makes the output reproducible.

```php
<?php
$doc = new DOMDocument();
$doc->loadHTML('<html><body><div id="ghead"><a class="nav active">Home</a></div></body></html>');
$body = $doc->getElementsByTagName('body')->item(0);
printNodes($body);

function printNodes(DOMNode $node, $depth = 0) {
    foreach ($node->childNodes as $child) {
        $label = $child->nodeName;
        if ($child instanceof DOMElement) {
            $id = $child->getAttribute('id');
            $classes = trim($child->getAttribute('class'));
            if ($id !== '') $label .= '#' . $id;
            if ($classes !== '') $label .= '.' . preg_replace('/\s+/', '.', $classes);
        }
        echo str_repeat('    ', $depth), $label, PHP_EOL;
        if ($child->hasChildNodes()) printNodes($child, $depth + 1);
    }
}
```

Run it in a terminal with the PHP DOM extension.

```text
div#ghead
    a.nav.active
        #text
```

The detail that matters is `$child->getAttribute()`. Reading from `$node` instead puts the parent's ID on its children. Whitespace in a formatted document can produce extra `#text` rows.
