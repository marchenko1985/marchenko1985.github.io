# XPath 1.0 examples for HTML links, text and positions

Use parentheses when a position applies to the entire result. `//a[last()]` can return one link per parent. `(//a)[last()]` returns the last link in document order. Positions start at one.

```xpath
//a
(//a)[last()]
(//table[@class='datatable']//input[@type='checkbox'])[2]
(//td[@class='order_cpu'])[position() > 2]
```

The last two examples select the second checkbox across matching tables and skip the first two matching cells. They assume an exact class attribute. To match a class token among other classes, pad the normalized value with spaces. This avoids matching `vacancyNameExtra`. I kept the original spelling of `proffesional_vacancyitem` because the selector must match the page.

```xpath
//a[contains(concat(' ', normalize-space(@class), ' '), ' vacancyName ')]
//div[contains(concat(' ', normalize-space(@class), ' '), ' proffesional_vacancyitem ')]//a[contains(concat(' ', normalize-space(@class), ' '), ' vacancyName ')]
```

`.` includes descendant text. Use a predicate on `text()` to test each direct text node separately. In XPath 1.0, `contains(text(), 'Hello')` would inspect only the first such node.

```xpath
//div[contains(., 'mebel')]
//*[text()[contains(., 'Hello')]]
//div[contains(., 'mebel') and contains(concat(' ', normalize-space(@class), ' '), ' y6 ')]
//*[name()='title' or name()='link']
```
