# Make EditArea the default editor for MODX chunks, snippets and plugins

The MODX manager gave me a small plain textarea for code. I wanted syntax highlighting and a readable font. I started with the bundled TinyMCE plugin and registered [EditArea](http://www.cdolivet.com/index.php?page=editArea) the same way. That worked only on forms that already offered an editor selector.

## The three paths through the manager

- `OnRichTextEditorRegister` adds EditArea to the list. `OnRichTextEditorInit` loads the scripts only when selected and initializes every supplied element with HTML highlighting.
- For chunks I found the selector in `manager/actions/mutate_htmlsnippet.dynamic.php`. It reads `$which_editor`, so `OnChunkFormPrerender` sets that variable before the form renders.
- Snippet and plugin forms had no selector. I used `OnSnipFormRender` and `OnPluginFormRender` to initialize the field named `post` directly with PHP highlighting.

These are the hooks from the [original plugin](http://code.google.com/p/modxeditarea/). Keep the script paths relative to the MODX base URL.

```php
/*    EVENTS
    OnRichTextEditorRegister
    OnRichTextEditorInit
    OnChunkFormPrerender
    OnSnipFormRender
    OnPluginFormRender
*/
$e = &$modx->Event;
switch ($e->name) {
    case "OnRichTextEditorRegister":
        $e->output("EditArea");
        break;

    case "OnRichTextEditorInit":
        if($editor=="EditArea") {
            $e->output('<script type="text/javascript" src="'.$modx->config['base_url'].'assets/plugins/editarea/edit_area/edit_area_full.js"></script>');
            $e->output('<script type="text/javascript" src="'.$modx->config['base_url'].'assets/plugins/editarea/ea_functions.js"></script>');
            foreach($elements as $element) {
                $e->output('<script type="text/javascript">initEditArea("'.$element.'", "'.$modx->config['manager_language'].'", "html")</script>');
            }
        }
        break;

    case "OnChunkFormPrerender":
        global $which_editor;
        $which_editor = 'EditArea';
        break;

    case "OnSnipFormRender":
    case "OnPluginFormRender":
        $e->output('<script type="text/javascript" src="'.$modx->config['base_url'].'assets/plugins/editarea/edit_area/edit_area_full.js"></script>');
        $e->output('<script type="text/javascript" src="'.$modx->config['base_url'].'assets/plugins/editarea/ea_functions.js"></script>');
        $e->output('<script type="text/javascript">initEditArea("post", "'.$modx->config['manager_language'].'", "php")</script>');
        break;

    default :
        return; // stop here - this is very important.
        break;
}
```

## assets/plugins/editarea/ea_functions.js

EditArea expects an ID, but some fields had only a name. The helper assigns an ID and copies changes back to the textarea for submission. This revision checks for an empty node list and uses the manager language instead of always selecting Russian.

```js
function onEditAreaChanged(id) {
  document.getElementById(id).value = editAreaLoader.getValue(id)
}

function getLangName(lang) {
  var res = ''

  switch (lang) {
    case 'english':
      res = 'en'
      break
    case 'russian':
      res = 'ru'
      break
    case 'russian-UTF8':
      res = 'ru'
      break
    default:
      res = 'en'
  }

  return res
}

function initEditArea(el_name, lang, syntax) {
  var elements = document.getElementsByName(el_name)
  if (!elements.length) return
  var el = elements.item(0)

  if (!el.id) el.id = el.name

  editAreaLoader.init({
    id: el.id,
    change_callback: 'onEditAreaChanged',
    language: getLangName(lang),
    start_highlight: true,
    allow_resize: 'y',
    allow_toggle: true,
    word_wrap: true,
    syntax: syntax,
    toolbar: 'undo, redo, |, select_font, |, syntax_selection, |, change_smooth_selection, highlight, reset_highlight, word_wrap',
    syntax_selection_allow: 'css,html,js,php,xml,sql'
  })
}
```
