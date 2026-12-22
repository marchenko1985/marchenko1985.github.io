# Translate a live page without replacing its controls

A button contains an icon, a label and a click handler. I wanted to translate the label and leave everything else alone. Assigning `button.textContent` would remove the icon. Rebuilding the parent with `innerHTML` would also lose listeners attached to the old button.

The trick was to walk **text nodes** and assign to `node.data`. The September 2023 experiment scanned the page once, then waited for 500 ms of quiet after DOM changes. It had a tiny dictionary for familiar labels such as “Повернутись” (Back) and sent the rest to Azure Translator through a Node proxy.

## Try it without a translation service

This reconstruction keeps the 500 ms delay and uses a local dictionary. Paste both blocks into the console on a blank page. Click the button before or after translation. Its icon should stay in place and the new label should eventually read “Done”.

```js
const panel = document.createElement("section");
panel.innerHTML = '<button><span aria-hidden="true">←</span> Повернутись</button>';
document.body.append(panel);
const button = panel.querySelector("button");
button.onclick = () => { button.lastChild.data = " Готово"; };

const labels = new Map([["Повернутись", "Back"], ["Готово", "Done"]]);
async function lookup(text) {
  return labels.get(text);
}
```

```js
function watchLabels(root, translate) {
  async function update(node) {
    const before = node.data;
    const text = before.trim();
    if (!/\p{Script=Cyrillic}/u.test(text)) return;
    const parent = node.parentElement;
    if (parent.isContentEditable ||
        parent.closest("script,style,noscript,textarea,code,pre,[translate=no]")) return;

    const result = await translate(text);
    if (result && root.contains(node) && node.data === before) {
      node.data = before.replace(text, () => result);
    }
  }

  function scan() {
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) update(walker.currentNode).catch(console.error);
  }

  let timer;
  const observer = new MutationObserver(() => {
    clearTimeout(timer);
    timer = setTimeout(scan, 500);
  });
  observer.observe(root, { childList: true, subtree: true, characterData: true });
  scan();
  return () => { observer.disconnect(); clearTimeout(timer); };
}

const stop = watchLabels(panel, lookup);
```

The original observer only watched `childList`. It saw a new button but missed a direct change to an existing text node. Watching `characterData` catches both the app's edits and our own writes. Here the English result fails the Cyrillic filter on the next scan. For translations within the same script, remember your own output per node to avoid translating it repeatedly.

The equality check after `await` matters. If the user clicks while “Back” is in flight, that old answer must not overwrite “Готово”. Call `stop()` to stop scheduling scans. It leaves existing translations in place.

## Connecting the proxy

The proxy posted an array like `[{"Text":"Готово"}]` to Azure Translator's `/translate?api-version=3.0&to=en` endpoint and read `response[0].translations[0].text`. The original guessed Russian or Ukrainian from a few letters. A short label often contains none of those letters. Pass the source locale when known or let the service detect it.

I would keep the subscription key on the server, restrict the proxy to authenticated callers and send only approved UI strings in a POST body. The prototype put text in URLs and logged both languages. A page-wide scan could easily send private messages along with the labels. Scope the walker to a known panel, batch distinct strings and cache by source locale, target locale and text.

A text node can be half a sentence when markup splits the phrase. Attributes such as placeholders and accessible names are outside this walk too. For an application I maintain, I would translate whole messages in the source and use this trick for a temporary overlay.
