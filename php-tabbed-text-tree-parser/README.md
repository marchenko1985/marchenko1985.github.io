# Turn tab-indented lines into an XML tree in PHP

I wanted one `item` per nonblank line with its text in a `value` attribute. Each leading tab means one level deeper. The original parser kept only the previous parent, which lost the correct ancestor when indentation dropped by several levels.

Keep the most recent node at each depth. When inserting a sibling, discard the old branch below it. Reject an indentation jump that would leave a node without a parent.

```php
class TabbedLinesTree {
    public static function parse(string $text, string $delimiter = "\t"): DOMDocument {
        if ($delimiter === '') throw new InvalidArgumentException('Empty delimiter');
        $dom = new DOMDocument('1.0', 'UTF-8');
        $dom->formatOutput = true;
        $parents = [$dom->appendChild($dom->createElement('items'))];

        foreach (preg_split('/\R/u', $text) as $index => $line) {
            if (trim($line) === '') continue;
            $depth = 0;
            while (strpos($line, $delimiter) === 0) {
                $line = substr($line, strlen($delimiter));
                $depth++;
            }
            if (!isset($parents[$depth])) {
                throw new InvalidArgumentException('Missing parent at line ' . ($index + 1));
            }
            $node = $dom->createElement('item');
            $node->setAttribute('value', trim($line));
            $parents[$depth]->appendChild($node);
            $parents = array_slice($parents, 0, $depth + 1);
            $parents[] = $node;
        }
        return $dom;
    }
}

$text = "Line 1\nLine 2\n\tLine 2.1\n\tLine 2.2\n\nLine 3";
echo TabbedLinesTree::parse($text)->saveXML();
```

```xml
<?xml version="1.0" encoding="UTF-8"?>
<items>
  <item value="Line 1"/>
  <item value="Line 2">
    <item value="Line 2.1"/>
    <item value="Line 2.2"/>
  </item>
  <item value="Line 3"/>
</items>
```

The snippet needs PHP’s DOM extension. If the source uses four spaces per level, pass `'    '` as the delimiter. The [original project and tests](TabbedLinesTree.tar.gz) predate the stack fix.
