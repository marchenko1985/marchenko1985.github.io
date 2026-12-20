# Adding syntax highlighting to a CMS textarea with EditArea

The MODX manager's small textarea made editing HTML and CSS difficult. EditArea 0.8.2 added syntax highlighting, tab handling, font selection and resizing while keeping the existing form field.

![EditArea toolbar and highlighted source](editareascreenshot.png)

The important connection is the matching `id`. The change callback copies the editor buffer back to the textarea that the CMS submits. This historical demo assumes the [EditArea distribution](https://sourceforge.net/projects/editarea/files/) is unpacked beside a static HTML file.

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
<script language="Javascript" type="text/javascript" src="editarea_0_8_2/edit_area/edit_area_full.js"></script>
<script language="Javascript" type="text/javascript">
        editAreaLoader.init({
            id:'example_1',
            change_callback:'onEditAreaChanged',
            language:'en',
            start_highlight:true,
            allow_resize:'y',
            allow_toggle:true,
            word_wrap:true,
            syntax:'php',
            toolbar:'undo, redo, |, select_font, |, syntax_selection, |, change_smooth_selection, highlight, reset_highlight',
            syntax_selection_allow:'css,html,js,php,xml,sql'
        });

        function onEditAreaChanged(id) {
            document.getElementById(id).value = editAreaLoader.getValue(id);
        }
    </script>
</head>
<body>
<textarea id="example_1" style="height: 150px; width: 100%;" name="test_1">
&lt;?php echo 'Hello world!'; ?&gt;
</textarea>
</body>
</html>
```

Serve the page as HTML. Escaping the PHP delimiters keeps them in the editor as source. The [MODX plugin](../plagin-editarea-dlya-modx/README.md) applied the same technique to manager fields.
