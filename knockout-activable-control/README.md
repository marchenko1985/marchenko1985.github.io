# Close a Knockout control when the user clicks outside it

My [original binding](activable.html.txt) applied an active class on click or touch and used a document listener to remove it. The ancestor walk started at `target.parentNode`, so clicking the trigger itself could immediately close it. `contains` includes the element itself.

This reduced binding also unregisters the document handler when Knockout removes the node.

```js
ko.bindingHandlers.activable = {
  init(element, valueAccessor) {
    const name = ko.unwrap(valueAccessor()) || 'active'
    function clicked(event) {
      element.classList.toggle(name, element.contains(event.target))
    }
    document.addEventListener('click', clicked)
    ko.utils.domNodeDisposal.addDisposeCallback(element, () => {
      document.removeEventListener('click', clicked)
    })
  }
}
```

Try clicking the trigger, a nested child and then a sibling. Only the last click should close the control. This relies on clicks reaching the document.
