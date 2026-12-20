# Select an inclusive range with Shift in jQuery UI Selectable

Remember the index of the last ordinary selection. On Shift selection, take the smaller index as the start and add one to the larger index because `slice` excludes its end. Selecting rows 5 then 2 should highlight 2, 3, 4 and 5.

```js
var prev = -1; // here we will store index of previous selection
$("tbody").selectable({
  selecting: function (e, ui) {
    // on select
    var curr = $(ui.selecting.tagName, e.target).index(ui.selecting); // get selecting item index
    if (e.shiftKey && prev > -1) {
      // if shift key was pressed and there is previous - select them all
      $(ui.selecting.tagName, e.target)
        .slice(Math.min(prev, curr), 1 + Math.max(prev, curr))
        .addClass("ui-selected");
      prev = -1; // and reset prev
    } else {
      prev = curr; // othervise just save prev
    }
  },
});
```

The [widget example](jquery.ui.shiftselectable.html.txt) keeps the previous index per instance and resets it after a range. It adds `ui-selected` directly. If another component listens for selection events, verify its state too. Styling a row does not fire an event for that row.

[Original discussion](https://stackoverflow.com/questions/9374743/enable-shift-multiselect-in-jquery-ui-selectable) and [standalone example](https://jsfiddle.net/mac2000/DJFaL/1/).
