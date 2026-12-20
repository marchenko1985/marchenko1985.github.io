# Edit a Knockout list through a temporary jQuery UI dialog model

In the [editable list](list.html.txt), `editItem` copies the selected row’s ID, name and price into `self.editor`. Inputs bind to that copy. Save writes the changed values back and appends the item only if it is new. Cancel simply closes the dialog.

That separation is what makes Cancel work. Binding the dialog directly to the selected row would change it as the user types. For nested objects, copying only the outer reference would have the same problem. The demo keeps changes in the browser.

[Original fiddle](https://jsfiddle.net/mac2000/N2zNk/).
