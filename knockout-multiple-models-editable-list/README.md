# Edit different question types in one Knockout list

I wanted experience questions and language questions in the same observable array. The list needs a common way to open, save and remove a question. Each type can supply different answer choices and its own editor fields.

The [complete HTML example](editablelist.html.txt) combines a [dialog callback](../jquery-ui-dialog-callback/README.md) with [question constructors](../knockout-inheritance/README.md). Follow the experience and language constructors first, then the list code that selects the editor and commits changes.

When extending this example, try two rows of the same type. The original prototype pattern can share observable values. Construct them per instance and verify that cancelling an edit leaves the selected row unchanged.
